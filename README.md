# Keep Awake

Keep your Mac awake from the menu bar, including when you close the lid.

![Keep Awake menu with both sleep-prevention switches on](docs/images/keep-awake-controls.png)

Keep Awake is a small macOS app with two independent switches:

- **Keep Awake** runs `caffeinate -disu` while the switch is on. It keeps the display awake and prevents idle sleep. Turning it off or quitting the app ends the session.
- **Stay Awake with Lid Closed** changes the system-wide `pmset disablesleep` setting. It stays on until you turn it off, including after you quit the app or restart your Mac.

The menu-bar cup fills when either switch is on. Click it to open the controls. The lid switch reflects changes made with `pmset` in Terminal, too.

## Install

The app targets Apple Silicon Macs running macOS 13 or later. You need an administrator account and Xcode Command Line Tools. Install the tools with `xcode-select --install` if needed.

Clone the repository, build the app, and install it:

```sh
git clone https://github.com/minh-mhl-le/keep-awake.git
cd keep-awake
zsh scripts/install-app.sh
```

Enter your Mac password when prompted. The installer builds and ad-hoc signs the app locally, installs it in `/Applications`, installs the helper, and opens the app. Look for the cup in the menu bar. There is no Dock icon. To open it again later, launch **Keep Awake** from Applications.

![Filled cup icon in the menu bar when sleep prevention is active](docs/images/menu-bar-icon.png)

The installer uses the existing sleep setting. If you already disabled sleep in Terminal, the lid switch will show as on. The app and helper were installed on the author's Mac running macOS 27, and the underlying sleep controls were tested. Reboot persistence has not yet been tested.

## How the lid switch works

Changing `disablesleep` requires administrator privileges. The installer sets up a root-owned system LaunchDaemon after a one-time administrator prompt. The helper accepts requests only from the installing macOS user and runs fixed commands to enable or disable `disablesleep`. Any process running as that user can request those two changes. The helper starts through launchd and the app reads the current setting with `pmset`.

The lid setting applies system-wide. Keeping a Mac awake with its lid closed can drain the battery and generate heat. Verify your own setup with a running job before relying on it. The `caffeinate` switch uses macOS sleep assertions, and its `-s` assertion applies only on AC power.

## Troubleshooting

- **The cup is missing.** Open **Keep Awake** from Applications. Check whether your menu bar or a menu-bar manager is hiding it.
- **The lid switch reports that the helper is unavailable.** Run `zsh scripts/install-app.sh` from the repository again and complete the administrator prompt. The helper is installed for the account that runs the installer.
- **The lid switch is on after quitting.** This setting persists until you turn it off. Reopen the app or run `sudo pmset -a disablesleep 0` to restore normal sleep behavior.
- **The Mac still sleeps.** Check the switches and power connection, then test your specific lid and display setup. macOS can override sleep assertions under some conditions.

## Build or uninstall

To build without installing, run `zsh scripts/build-app.sh`. The app bundle and helper are written to `dist/`.

To uninstall, run:

```sh
zsh scripts/uninstall-app.sh
```

The uninstaller removes the app and helper after administrator authentication. It leaves the system sleep setting as it is. Turn off **Stay Awake with Lid Closed** first, or run `sudo pmset -a disablesleep 0` afterward to restore normal sleep behavior.

## License

[MIT](LICENSE).
