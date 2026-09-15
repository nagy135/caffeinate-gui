import AppKit
import SwiftUI

private struct AwakeCard: View {
    let quit: () -> Void

    var body: some View {
        Button(action: quit) {
            HStack(spacing: 14) {
                Image(systemName: "cup.and.saucer.fill")
                    .font(.system(size: 27, weight: .medium))
                    .foregroundStyle(.orange)
                    .frame(width: 42, height: 42)
                    .background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 4) {
                    Text("Keeping your Mac awake")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Click anywhere to stop & quit")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(18)
            .frame(width: 332, height: 84)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(.primary.opacity(0.08)))
        .accessibilityLabel("Keeping your Mac awake. Stop caffeinate and quit.")
        .help("Stop keeping your Mac awake and quit Caffeinate")
    }
}

private final class AwakePanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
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
            try process.run()
            caffeinate = process
        } catch {
            showError("Could not start caffeinate: \(error.localizedDescription)")
            return
        }

        let panel = AwakePanel(
            contentRect: NSRect(x: 0, y: 0, width: 332, height: 84),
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
        panel.contentView = NSHostingView(rootView: AwakeCard {
            NSApp.terminate(nil)
        })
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
        caffeinate?.terminationHandler = nil
        if let caffeinate, caffeinate.isRunning {
            caffeinate.terminate()
            caffeinate.waitUntilExit()
        }
    }
}

let application = NSApplication.shared
let delegate = AppDelegate()
application.delegate = delegate
application.setActivationPolicy(.regular)
application.run()
