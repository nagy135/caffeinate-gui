# Caffeinate

A native macOS app that keeps your Mac awake while a small card is visible in the top-right corner. Click anywhere on the card to stop caffeinate and quit. You can also quit from the Dock or with Command-Q when the app is active.

## Build and run

Requires macOS 13 or later and Apple's Command Line Tools (`xcode-select --install`). No dependencies or Xcode project are needed.

```sh
./scripts/build.sh
open build/Caffeinate.app
```

Drag `build/Caffeinate.app` into Applications to install it. The build targets the Mac's current architecture and is locally ad-hoc signed.

## Behavior

- Starts `/usr/bin/caffeinate -dimsu -w <app-pid>` on launch.
- Keeps a floating card on the primary display, below the menu bar, across Spaces.
- Stops its own caffeinate process on quit. The PID watcher also releases assertions if the app crashes or is force-quit.
- Uses a normal Dock icon and Quit menu. Requires no notification permission.

The flags prevent display sleep (`-d`), idle system sleep (`-i`), and disk idle sleep (`-m`); prevent system sleep on AC power (`-s`); and declare user activity (`-u`, which defaults to five seconds). Other assertions remain active for the app's lifetime. macOS still controls lid-close sleep and critical battery behavior.
