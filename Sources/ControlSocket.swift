import Foundation

// Local datagrams work across login sessions (including SSH) without a network listener.
final class ControlSocket {
    private static let directory = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Caffeinate")
    private static let server = "app.sock"
    private let fd: Int32
    private let path: String
    private let serverLock: FileHandle?
    private var source: DispatchSourceRead?

    private static func check<T: SignedInteger>(_ result: T) throws -> T {
        guard result >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        return result
    }

    private static func withAddress<T>(_ path: String, _ body: (UnsafePointer<sockaddr>, socklen_t) -> T) throws -> T {
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let size = MemoryLayout.size(ofValue: address.sun_path)
        guard path.utf8.count < size else { throw POSIXError(.ENAMETOOLONG) }
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: path.utf8) }
        address.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
        return withUnsafePointer(to: address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { body($0, socklen_t($0.pointee.sa_len)) }
        }
    }

    private init(name: String) throws {
        try FileManager.default.createDirectory(
            at: Self.directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700]
        )
        // Only the GUI holds the lock. A crash releases it even if the socket file remains.
        if name == Self.server {
            let lock = open(Self.directory.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_EXLOCK | O_NONBLOCK | O_CLOEXEC)
            if lock == -1, errno == EWOULDBLOCK { throw POSIXError(.EADDRINUSE) }
            serverLock = FileHandle(fileDescriptor: try Self.check(lock), closeOnDealloc: true)
        } else {
            serverLock = nil
        }
        path = Self.directory.appendingPathComponent(name).path
        let socketFD = try Self.check(socket(AF_UNIX, SOCK_DGRAM, 0))
        do {
            _ = try Self.check(fcntl(socketFD, F_SETFD, FD_CLOEXEC))
            unlink(path)
            _ = try Self.check(Self.withAddress(path) { bind(socketFD, $0, $1) })
            fd = socketFD
        } catch {
            close(socketFD)
            throw error
        }
    }

    deinit {
        unlink(path)
        if let source {
            source.cancel()
        } else {
            close(fd)
        }
    }

    static func listen(_ handle: @escaping (String) -> String) throws -> ControlSocket {
        let socket = try ControlSocket(name: server)
        let source = DispatchSource.makeReadSource(fileDescriptor: socket.fd, queue: .main)
        source.setCancelHandler { [fd = socket.fd] in close(fd) }
        source.setEventHandler { [weak socket] in
            guard let socket else { return }
            var client = sockaddr_un()
            var length = socklen_t(MemoryLayout.size(ofValue: client))
            var bytes = [UInt8](repeating: 0, count: 256)
            withUnsafeMutablePointer(to: &client) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { address in
                    let count = recvfrom(socket.fd, &bytes, bytes.count, MSG_DONTWAIT, address, &length)
                    guard count > 0, count < bytes.count else { return }
                    let reply = handle(String(decoding: bytes.prefix(count), as: UTF8.self))
                    _ = reply.withCString { sendto(socket.fd, $0, reply.utf8.count, MSG_DONTWAIT, address, length) }
                }
            }
        }
        socket.source = source
        source.resume()
        return socket
    }

    static func request(_ message: String) throws -> String {
        let client = try ControlSocket(name: "\(getpid()).sock")
        let path = directory.appendingPathComponent(server).path
        _ = try check(withAddress(path) { address, length in
            message.withCString { sendto(client.fd, $0, message.utf8.count, MSG_DONTWAIT, address, length) }
        })
        var descriptor = pollfd(fd: client.fd, events: Int16(POLLIN), revents: 0)
        guard try check(poll(&descriptor, 1, 3000)) > 0 else { throw POSIXError(.ETIMEDOUT) }
        var bytes = [UInt8](repeating: 0, count: 256)
        let count = try check(recv(client.fd, &bytes, bytes.count, MSG_DONTWAIT))
        return String(decoding: bytes.prefix(count), as: UTF8.self)
    }
}
