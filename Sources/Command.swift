import Foundation

enum Command: Equatable {
    case status
    case set(Int?)
    case extend(Int)
    case quit

    static let help = """
    Usage: caffeinate-gui <command>

      status            Show the running timer, unlimited, or stopped
      set 3h            Start a new countdown from now
      extend 30m        Add time to the current countdown
      unlimited         Clear the timer and stay awake
      quit              Stop keeping the Mac awake and quit

    Durations are positive whole numbers followed by h, m, or s.
    Open Caffeinate.app first. Commands never start another instance.
    """

    init?(_ args: [String]) {
        switch args {
        case ["status"]: self = .status
        case ["unlimited"], ["set", "unlimited"]: self = .set(nil)
        case ["quit"]: self = .quit
        default:
            guard args.count == 2, let unit = args[1].last,
                  let multiplier = ["h": 3600, "m": 60, "s": 1][String(unit)],
                  let amount = Int(args[1].dropLast()), amount > 0,
                  amount <= Int(Int32.max) / multiplier else { return nil }
            let seconds = amount * multiplier
            switch args[0] {
            case "set": self = .set(seconds)
            case "extend": self = .extend(seconds)
            default: return nil
            }
        }
    }

    static func runCLI(_ args: [String]) -> Int32 {
        if args.isEmpty || args == ["help"] || args == ["--help"] || args == ["-h"] {
            print(help)
            return 0
        }
        guard let command = Command(args) else {
            fputs("Invalid command or duration.\n\(help)\n", stderr)
            return 2
        }
        do {
            let reply = try ControlSocket.request(args.joined(separator: " "))
            if reply.hasPrefix("error:") {
                fputs("\(reply)\n", stderr)
                return 1
            }
            print(reply)
            return 0
        } catch let error as POSIXError where [.ENOENT, .ECONNREFUSED].contains(error.code) {
            if command == .status {
                print("stopped")
                return 0
            }
            fputs("Caffeinate is not running. Open Caffeinate.app first.\n", stderr)
        } catch {
            fputs("Could not contact Caffeinate: \(error.localizedDescription)\n", stderr)
        }
        return 1
    }
}
