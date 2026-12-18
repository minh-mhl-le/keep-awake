# Roadmap

Updated 2026-12-18. Keep Awake is a macOS menu-bar app with two sleep switches; it was published on 2026-11-28, works as documented, and has one documented test still open.

## Now
- **Test reboot persistence of the lid switch.** The README says the app, helper and sleep controls were tested on macOS 27, but reboot persistence was not. Turn on Stay Awake with Lid Closed, restart the Mac, and check that sleep stays disabled and the switch still reads on. Done when the README states the result. (README.md, a5dcac8)

## Recently done
- Show the controls in the README (#2)
- Add the menu-bar app, installer and MIT license (#1)
- Clarify tested macOS behavior (a5dcac8)
- Stop the running app before reinstalling (e28f535)
- Preserve command lookup in installer scripts (56d637d)
