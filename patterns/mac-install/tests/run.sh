#!/usr/bin/env bash
#
# Tests for what mac-install.sh refuses, through `make install`, on small
# bundles in a temporary directory, never /Applications. Nothing is launched.
# The one install that succeeds is unregistered again.
#
# Usage: patterns/mac-install/tests/run.sh
set -euo pipefail

FILES="$(cd "$(dirname "${BASH_SOURCE[0]}")/../files" && pwd)"
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
cd "$TMP"
mkdir Applications
ln -s "$FILES/scripts" scripts
ln -s "$FILES/mk" mk
printf 'MAC_INSTALL_BUILD := built\nbuilt:\ninclude mk/mac-install.mk\n' >Makefile

ID="com.example.MacInstallTest"

# app <name> <bundle id> [codesign options]
app() {
	local plist="$1.app/Contents/Info.plist"
	mkdir -p "$1.app/Contents/MacOS"
	cp /usr/bin/true "$1.app/Contents/MacOS/main"
	plutil -create xml1 "$plist"
	plutil -insert CFBundleIdentifier -string "$2" "$plist"
	plutil -insert CFBundleExecutable -string main "$plist"
	plutil -insert CFBundleVersion -string 1 "$plist"
	[ "$1" != Keyed ] || plutil -insert ScratchBuild -bool YES "$plist"
	codesign --force --sign - "${@:3}" "$1.app" 2>/dev/null
}

FAILED=0
# expect <description> <exit status> <text> <app> [make arguments]
expect() {
	local status=0
	make install MAC_INSTALL_DIR="$TMP/Applications" MAC_INSTALL_APP="$4.app" "${@:5}" >out 2>&1 || status=$?
	if [ "$status" = "$2" ] && grep -qF -- "$3" out && { [ "$2" = 0 ] || [ ! -e "Applications/$4.app" ]; }; then
		echo "✓ $1"
	else
		FAILED=1
		echo "✗ $1: exit $status, expected $2 with \"$3\"" >&2
		sed 's/^/    /' out >&2
	fi
}

app Good "$ID"
app Scratched "$ID.scratch"
app Keyed "$ID"
app Posing "$ID" --identifier "$ID.scratch"
app Requires "$ID" -r="designated => identifier \"$ID.scratch\""
app Wide "$ID" -r="designated => identifier \"$ID\" or identifier \"$ID.scratch\""
app Mixed "$ID" -r="designated => cdhash H\"0000000000000000000000000000000000000000\" or identifier \"$ID.scratch\" or identifier \"$ID\""
app Named "$ID" -r="designated => identifier \"$ID\""
expect "installs the app the project names" 0 "✓ installed" Good MAC_INSTALL_BUNDLE_ID="$ID"
"$LSREGISTER" -u "$TMP/Applications/Good.app"
expect "refuses the scratch bundle id" 2 "a scratch build's bundle id" Scratched MAC_INSTALL_BUNDLE_ID="$ID"
expect "refuses it even when the project names it" 2 "a scratch build's bundle id" Scratched MAC_INSTALL_BUNDLE_ID="$ID.scratch"
expect "refuses ScratchBuild = YES" 2 "is a scratch build" Keyed MAC_INSTALL_BUNDLE_ID="$ID"
expect "refuses the scratch build's requirement" 2 "a designated requirement that is not its own" Requires MAC_INSTALL_BUNDLE_ID="$ID"
expect "refuses a requirement the scratch build meets" 2 "a designated requirement that is not its own" Wide MAC_INSTALL_BUNDLE_ID="$ID"
expect "refuses it beside a cdhash too" 2 "a designated requirement that is not its own" Mixed MAC_INSTALL_BUNDLE_ID="$ID"
expect "installs one with its own, and strips the variable" 0 "✓ installed" Named MAC_INSTALL_BUNDLE_ID="$ID  "
"$LSREGISTER" -u "$TMP/Applications/Named.app"
expect "refuses an app signed as another" 2 "is not signed as $ID" Posing MAC_INSTALL_BUNDLE_ID="$ID"
rm -r Applications/Good.app
expect "refuses another app" 2 "not com.example.Other" Good MAC_INSTALL_BUNDLE_ID=com.example.Other
expect "wants MAC_INSTALL_BUNDLE_ID" 2 "set MAC_INSTALL_APP and MAC_INSTALL_BUNDLE_ID" Good

[ "$FAILED" = 0 ] || exit 1
echo "all passed"
