# Caffeinate

A native macOS app that keeps your Mac awake while a small card is visible in the top-right corner. By default it runs until you quit.

Choose **Set timer** and select **1 hour**, **3 hours**, or **6 hours**. The countdown appears beside “Keeping your Mac awake.” When it reaches zero, Caffeinate quits and your normal sleep settings take over.

Under **Change timer**, choose **Unlimited** to clear the countdown and keep your Mac awake until you quit. Choosing another duration starts a fresh countdown.

To quit early, click anywhere on the card outside the timer menu. You can also quit from the Dock or with Q or Command-Q when the app is focused.

## Build and run

Requires macOS 13 or later and Apple's Command Line Tools (`xcode-select --install`). No dependencies or Xcode project are needed.

```sh
./scripts/build.sh
open build/Caffeinate.app
```

Drag `build/Caffeinate.app` into Applications to install it. The build targets the Mac's current architecture and is locally ad-hoc signed.

## Command line

Link the app's executable into a directory on your PATH. The name `caffeinate-gui` selects CLI mode and leaves Apple's `/usr/bin/caffeinate` alone.

```sh
mkdir -p "$HOME/.local/bin"
ln -s /Applications/Caffeinate.app/Contents/MacOS/Caffeinate "$HOME/.local/bin/caffeinate-gui"
```

Open Caffeinate normally, then run commands on that Mac as the same user. The CLI and card share one timer. An agent over SSH can use the full path `~/.local/bin/caffeinate-gui` if its PATH differs.

```sh
caffeinate-gui status       # Show stopped, unlimited, or the UTC deadline and seconds left
caffeinate-gui set 3h       # Three hours from now
caffeinate-gui extend 30m   # Add 30 minutes to the existing deadline
caffeinate-gui unlimited    # Clear the countdown and keep running
caffeinate-gui quit         # Stop keeping the Mac awake and quit
```

Use whole positive durations ending in `h`, `m`, or `s`. The CLI prints the resulting state and exits. It communicates through a local Unix socket and never opens a second card. If the app is closed, `status` prints `stopped` and changes fail. To start it from the shell, run `open /Applications/Caffeinate.app`. Run `caffeinate-gui --help` for usage.

After building, run `./scripts/test-cli.sh` to test against a separate temporary session.

## Behavior

- Starts `/usr/bin/caffeinate -dimsu -w <app-pid>` on launch.
- Keeps a floating card on the primary display, below the menu bar, across Spaces.
- Stops its own caffeinate process on quit. The PID watcher also releases assertions if the app crashes or is force-quit.
- Uses a normal Dock icon and Quit menu. Requires no notification permission.

The flags prevent display sleep (`-d`), idle system sleep (`-i`), and disk idle sleep (`-m`); prevent system sleep on AC power (`-s`); and declare user activity (`-u`, which defaults to five seconds). Other assertions remain active for the app's lifetime. macOS still controls lid-close sleep and critical battery behavior.
