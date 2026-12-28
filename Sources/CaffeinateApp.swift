import AppKit
import SwiftUI

private final class AwakeSession: ObservableObject {
    @Published private(set) var countdown: ClosedRange<Date>?
    private var timer: Timer?

    func setTimer(seconds: Int?) {
        let now = Date()
        update(seconds.map { now...now.addingTimeInterval(TimeInterval($0)) })
    }

    private func update(_ interval: ClosedRange<Date>?) {
        timer?.invalidate()
        timer = nil
        countdown = interval
        guard let interval else { return }
        let timer = Timer(fire: interval.upperBound, interval: 0, repeats: false) { _ in
            NSApp.terminate(nil)
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func handle(_ message: String) -> String {
        guard let command = Command(message.components(separatedBy: " ")) else {
            return "error: Invalid command."
        }
        switch command {
        case .status:
            break
        case .set(let seconds):
            setTimer(seconds: seconds)
        case .extend(let seconds):
            guard let countdown else { return "error: Already unlimited. Use set to start a countdown." }
            update(countdown.lowerBound...countdown.upperBound.addingTimeInterval(TimeInterval(seconds)))
        case .quit:
            // Send the reply before shutting down the control socket.
            DispatchQueue.main.async { NSApp.terminate(nil) }
            return "quitting"
        }
        guard let deadline = countdown?.upperBound else { return "unlimited" }
        let remaining = max(0, Int(ceil(deadline.timeIntervalSinceNow)))
        let unit = remaining == 1 ? "second" : "seconds"
        return "timed until \(deadline.ISO8601Format()) (\(remaining) \(unit) remaining)"
    }
}

private struct AwakeCard: View {
    static let size = CGSize(width: 368, height: 84)
    let quit: () -> Void
    @ObservedObject var session: AwakeSession

    private var timerMenu: some View {
        Menu(session.countdown == nil ? "Set timer" : "Change timer") {
            Button("Unlimited") {
                session.setTimer(seconds: nil)
            }
            ForEach([1, 3, 6], id: \.self) { hours in
                Button(hours == 1 ? "1 hour" : "\(hours) hours") {
                    session.setTimer(seconds: hours * 3600)
                }
            }
        }
        .controlSize(.small)
        .fixedSize()
        .help("Set a quit timer or choose Unlimited to keep your Mac awake until you quit")
    }

    var body: some View {
        Button(action: quit) {
            HStack(spacing: 12) {
                Image(systemName: "cup.and.saucer.fill")
                    .font(.system(size: 27, weight: .medium))
                    .foregroundStyle(.orange)
                    .frame(width: 42, height: 42)
                    .background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text("Keeping your Mac awake")
                            .font(.system(size: 14, weight: .semibold))
                        if let countdown = session.countdown {
                            Text(timerInterval: countdown)
                                .font(.system(size: 13, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                                .fixedSize()
                        }
                    }
                    Text("Click or press Q to quit")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(height: 42, alignment: .top)
            }
            .padding(18)
            .frame(width: Self.size.width, height: Self.size.height)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .keyboardShortcut("q", modifiers: [])
        .accessibilityHint("Stop caffeinate and quit.")
        .help("Stop keeping your Mac awake and quit Caffeinate (Q)")
        .overlay(alignment: .bottomTrailing) {
            timerMenu.padding(.trailing, 18).padding(.bottom, 18)
        }
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(.primary.opacity(0.08)))
    }
}

private final class AwakePanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let session = AwakeSession()
    private var control: ControlSocket?
    private var caffeinate: Process?
    private var panel: NSPanel?
    private var isQuitting = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        installMenu()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
        // Watching our PID also releases assertions after a crash or force quit.
        process.arguments = ["-dimsu", "-w", String(ProcessInfo.processInfo.processIdentifier)]
        process.terminationHandler = { [weak self] _ in
            DispatchQueue.main.async {
                guard let self, !self.isQuitting else { return }
                self.showError("The keep-awake process stopped. Relaunch Caffeinate to keep your Mac awake again.")
            }
        }
        do {
            control = try ControlSocket.listen(session.handle)
            try process.run()
            caffeinate = process
        } catch {
            if (error as? POSIXError)?.code == .EADDRINUSE {
                NSApp.terminate(nil)
                return
            }
            showError("Could not start Caffeinate: \(error.localizedDescription)")
            return
        }

        let panel = AwakePanel(
            contentRect: NSRect(origin: .zero, size: AwakeCard.size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.title = "Caffeinate — Keeping your Mac awake"
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = NSHostingView(rootView: AwakeCard(quit: { NSApp.terminate(nil) }, session: session))
        self.panel = panel
        positionPanel()
        panel.orderFrontRegardless()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(positionPanel),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    @objc private func positionPanel() {
        guard let panel, let screen = NSScreen.screens.first else { return }
        let visible = screen.visibleFrame
        panel.setFrameOrigin(NSPoint(
            x: visible.maxX - panel.frame.width - 16,
            y: visible.maxY - panel.frame.height - 16
        ))
    }

    private func installMenu() {
        let menu = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Quit Caffeinate", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        menu.addItem(appItem)
        NSApp.mainMenu = menu
    }

    private func showError(_ message: String) {
        let alert = NSAlert()
        alert.messageText = "Caffeinate stopped"
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Quit")
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
        NSApp.terminate(nil)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        panel?.orderFrontRegardless()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        isQuitting = true
        control = nil
        caffeinate?.terminationHandler = nil
        if let caffeinate, caffeinate.isRunning {
            caffeinate.terminate()
            caffeinate.waitUntilExit()
        }
    }
}
