#!/bin/zsh
set -euo pipefail

[[ $EUID -eq 0 && $# -eq 2 && "$1" == <1-> && "$1" == "${SUDO_UID:-}" ]] || { print -u2 'Run through install-app.sh.'; exit 1; }
USER_ID=$1
SOURCE_DIR=$2
HELPER_DIR=/Library/PrivilegedHelperTools
HELPER="$HELPER_DIR/com.minh.keepawake.helper"
PLIST=/Library/LaunchDaemons/com.minh.keepawake.helper.plist
APP='/Applications/Keep Awake.app'

if [[ ! -e "$HELPER_DIR" && ! -L "$HELPER_DIR" ]]; then
  /usr/bin/install -d -o root -g wheel -m 755 "$HELPER_DIR"
fi
for target_path in /Library "$HELPER_DIR" /Library/LaunchDaemons; do
  [[ -d "$target_path" && ! -L "$target_path" && $(/usr/bin/stat -f '%u' "$target_path") == 0 ]] || { print -u2 "Unsafe directory: $target_path"; exit 1; }
  mode=$(/usr/bin/stat -f '%Lp' "$target_path")
  (( (8#$mode & 8#22) == 0 )) || { print -u2 "Directory is writable by other users: $target_path"; exit 1; }
done
if { [[ -e "$PLIST" ]] && [[ ! -e "$HELPER" ]]; } || { [[ ! -e "$PLIST" ]] && [[ -e "$HELPER" ]]; }; then
  print -u2 'The existing helper installation is incomplete. Resolve it before installing.'
  exit 1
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
[[ -x "$SOURCE_DIR/KeepAwakeHelper" && -d "$SOURCE_DIR/Keep Awake.app" ]] || { print -u2 'Build output is missing.'; exit 1; }
if [[ -e "$APP" || -L "$APP" ]]; then
  [[ -d "$APP" && ! -L "$APP" && $(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$APP/Contents/Info.plist" 2>/dev/null) == 'com.minh.keepawake' ]] || { print -u2 "Another app exists at $APP."; exit 1; }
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
    print -u2 'Keep Awake is still running. Quit it and retry installation.'
    exit 1
  fi
fi

TEMP_DIR=$(mktemp -d /private/tmp/keepawake-install.XXXXXXXX)
APP_TEMP=$(mktemp -d "$HELPER_DIR/.keepawake-install.XXXXXXXX")
CHANGING=0
PREVIOUS_LOADED=0
PREVIOUS_APP=0
NEW_APP=0
rollback() {
  local result=$?
  if (( result != 0 && CHANGING )); then
    if (( NEW_APP )); then rm -rf "$APP"; fi
    if (( PREVIOUS_APP )); then mv "$APP_TEMP/previous.app" "$APP" || print -u2 'Could not restore the previous app.'; fi
    if /bin/launchctl print system/com.minh.keepawake.helper >/dev/null 2>&1; then /bin/launchctl bootout system/com.minh.keepawake.helper || print -u2 'Could not stop the new helper.'; fi
    if [[ -f "$TEMP_DIR/previous.helper" ]]; then
      /usr/bin/install -o root -g wheel -m 755 "$TEMP_DIR/previous.helper" "$HELPER" || print -u2 'Could not restore the previous helper.'
      /usr/bin/install -o root -g wheel -m 644 "$TEMP_DIR/previous.plist" "$PLIST" || print -u2 'Could not restore the previous helper configuration.'
      if (( PREVIOUS_LOADED )); then /bin/launchctl bootstrap system "$PLIST" || print -u2 'Could not restart the previous helper.'; fi
    else
      rm -f "$HELPER" "$PLIST"
    fi
  fi
  if (( result != 0 && CHANGING )); then
    print -u2 "Recovery files are in $TEMP_DIR and $APP_TEMP."
  else
    rm -rf "$TEMP_DIR" "$APP_TEMP"
  fi
}
trap rollback EXIT
cat > "$TEMP_DIR/helper.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>com.minh.keepawake.helper</string>
<key>ProgramArguments</key><array><string>$HELPER</string><string>$USER_ID</string></array>
<key>Sockets</key><dict><key>Listener</key><dict>
<key>SockPathName</key><string>/var/run/com.minh.keepawake.sock</string>
<key>SockPathOwner</key><integer>$USER_ID</integer>
<key>SockPathMode</key><integer>384</integer>
</dict></dict>
</dict></plist>
PLIST
/usr/bin/plutil -lint "$TEMP_DIR/helper.plist"
/usr/bin/ditto "$SOURCE_DIR/Keep Awake.app" "$APP_TEMP/Keep Awake.app"
/usr/bin/codesign --verify --strict "$APP_TEMP/Keep Awake.app"
/usr/sbin/chown -R root:wheel "$APP_TEMP/Keep Awake.app"

if [[ -e "$PLIST" ]]; then
  cp -p "$HELPER" "$TEMP_DIR/previous.helper"
  cp -p "$PLIST" "$TEMP_DIR/previous.plist"
fi
if /bin/launchctl print system/com.minh.keepawake.helper >/dev/null 2>&1; then
  [[ -f "$TEMP_DIR/previous.plist" ]] || { print -u2 'An unrecognized helper is already loaded.'; exit 1; }
  PREVIOUS_LOADED=1
  CHANGING=1
  /bin/launchctl bootout system/com.minh.keepawake.helper
fi
CHANGING=1
/usr/bin/install -o root -g wheel -m 755 "$SOURCE_DIR/KeepAwakeHelper" "$HELPER"
/usr/bin/install -o root -g wheel -m 644 "$TEMP_DIR/helper.plist" "$PLIST"
/bin/launchctl bootstrap system "$PLIST"

if [[ -d "$APP" ]]; then
  mv "$APP" "$APP_TEMP/previous.app"
  PREVIOUS_APP=1
fi
mv "$APP_TEMP/Keep Awake.app" "$APP"
NEW_APP=1
CHANGING=0
print 'Installed Keep Awake and its helper.'
