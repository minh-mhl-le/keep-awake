# Keep Awake

A small macOS menu-bar app for keeping a Mac awake.

- **Keep Awake** runs `caffeinate -disu` while the switch is on. Quitting the app ends that session.
- **Stay Awake with Lid Closed** controls the system-wide `pmset -a disablesleep` setting. It persists when the app quits or the Mac restarts. The app reads the system setting, including changes made in Terminal.

The menu-bar icon fills when either setting is on. Open it to change the switches or quit.

## Install

On an Apple Silicon Mac with macOS 13 or later and Xcode Command Line Tools installed, run:

```sh
zsh scripts/install-app.sh
```

The installer builds the app, asks once for administrator authentication, installs it in `/Applications`, installs a privileged helper, and opens the app. The helper accepts requests from the installing macOS user and can only turn `disablesleep` on or off. Any process running as that user can request those two changes. Installing leaves the existing sleep setting untouched.

The helper is installed as a system LaunchDaemon and can start after a reboot. Its installation and behavior should be verified on the target Mac, including a closed-lid test with a running job. Keeping a Mac awake with its lid closed may drain its battery and generate heat.

## Remove

```sh
zsh scripts/uninstall-app.sh
```

Removal leaves the current system sleep setting in place. To restore normal sleep, turn off **Stay Awake with Lid Closed** before removing the app, or run `sudo pmset -a disablesleep 0` afterward.

To build without installing, run `zsh scripts/build-app.sh`. The app and helper are written to `dist/`.
