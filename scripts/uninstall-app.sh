#!/bin/zsh
set -euo pipefail
ROOT_DIR=${0:A:h:h}
if [[ $EUID -ne 0 ]]; then
  print 'Administrator authentication removes the app and its helper.'
  exec sudo "$ROOT_DIR/scripts/uninstall-app.sh"
fi
HELPER=/Library/PrivilegedHelperTools/com.minh.keepawake.helper
PLIST=/Library/LaunchDaemons/com.minh.keepawake.helper.plist
APP='/Applications/Keep Awake.app'
if [[ -e "$APP" || -L "$APP" ]]; then
  [[ -d "$APP" && ! -L "$APP" && $(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$APP/Contents/Info.plist" 2>/dev/null) == 'com.minh.keepawake' ]] || { print -u2 'Another app occupies the installation path.'; exit 1; }
fi
for target_path in "$HELPER" "$PLIST"; do
  if [[ -e "$target_path" || -L "$target_path" ]]; then
    [[ -f "$target_path" && ! -L "$target_path" && $(/usr/bin/stat -f '%u' "$target_path") == 0 ]] || { print -u2 "Unsafe existing file: $target_path"; exit 1; }
    mode=$(/usr/bin/stat -f '%Lp' "$target_path")
    (( (8#$mode & 8#22) == 0 )) || { print -u2 "Existing file is writable by other users: $target_path"; exit 1; }
  fi
done
if [[ -e "$PLIST" ]]; then
  [[ $(/usr/libexec/PlistBuddy -c 'Print Label' "$PLIST" 2>/dev/null) == 'com.minh.keepawake.helper' && $(/usr/libexec/PlistBuddy -c 'Print ProgramArguments:0' "$PLIST" 2>/dev/null) == "$HELPER" ]] || { print -u2 'The existing helper configuration is not recognized.'; exit 1; }
fi
APP_PROCESS='^/Applications/Keep Awake\.app/Contents/MacOS/KeepAwake([[:space:]].*)?$'
running=(${(f)"$(/usr/bin/pgrep -f "$APP_PROCESS" || true)"})
if (( ${#running} )); then
  /bin/kill -TERM $running 2>/dev/null || true
  for attempt in {1..50}; do
    /usr/bin/pgrep -f "$APP_PROCESS" >/dev/null || break
    sleep 0.1
  done
  if /usr/bin/pgrep -f "$APP_PROCESS" >/dev/null; then
    print -u2 'Keep Awake is still running. Quit it and retry uninstalling.'
    exit 1
  fi
fi
if [[ -e "$PLIST" ]]; then
  if /bin/launchctl print system/com.minh.keepawake.helper >/dev/null 2>&1; then
    /bin/launchctl bootout system/com.minh.keepawake.helper
  fi
  rm "$PLIST"
fi
if [[ -e "$HELPER" || -L "$HELPER" ]]; then
  rm "$HELPER"
fi
if [[ -e "$APP" || -L "$APP" ]]; then
  rm -rf "$APP"
fi
print 'Removed Keep Awake and its helper. The sleep setting was left as it is.'
