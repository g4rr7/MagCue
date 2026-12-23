#!/bin/bash
set -eu
label=local.maghue.beacon
domain=gui/$(id -u)
file="$HOME/Library/LaunchAgents/$label.plist"
data="$HOME/Library/Application Support/MagHue/Beacon"
ctl=/Applications/MagHue.app/Contents/Resources/Beacon/agent-beacon
test -x "$ctl"
mkdir -p "$HOME/Library/LaunchAgents" "$data"
chmod 700 "$data"
tmp=$(mktemp "$file.XXXXXX")
trap 'rm -f "$tmp"' EXIT
plutil -create xml1 "$tmp"
plutil -insert Label -string "$label" "$tmp"
plutil -insert ProgramArguments -array "$tmp"
plutil -insert ProgramArguments.0 -string "$ctl" "$tmp"
plutil -insert ProgramArguments.1 -string run "$tmp"
plutil -insert RunAtLoad -bool true "$tmp"
plutil -insert KeepAlive -dictionary "$tmp"
plutil -insert KeepAlive.SuccessfulExit -bool false "$tmp"
plutil -insert ProcessType -string Background "$tmp"
plutil -insert ThrottleInterval -integer 30 "$tmp"
for key in StandardErrorPath StandardOutPath; do
  plutil -insert "$key" -string "$data/controller.log" "$tmp"
done
mv "$tmp" "$file"
launchctl bootout "$domain/$label" 2>/dev/null || true
sleep 2
launchctl bootstrap "$domain" "$file"
"$ctl" install-hooks codex
