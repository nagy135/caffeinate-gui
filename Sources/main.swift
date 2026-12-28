import AppKit

// argv[0] preserves the CLI symlink even for agents without a terminal.
let arguments = Array(CommandLine.arguments.dropFirst())
let invokedName = (CommandLine.arguments[0] as NSString).lastPathComponent
let hasCommand = arguments.first.map { !$0.hasPrefix("-") || $0 == "--help" || $0 == "-h" } ?? false
if invokedName == "caffeinate-gui" || hasCommand {
    exit(Command.runCLI(arguments))
}

let application = NSApplication.shared
let delegate = AppDelegate()
application.delegate = delegate
application.setActivationPolicy(.regular)
application.run()
