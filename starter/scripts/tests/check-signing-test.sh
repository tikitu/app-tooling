#!/usr/bin/env bash
#
# check-signing-test.sh — tests for check-signing.sh, on small bundles signed
# ad hoc in a temporary directory. They are never launched.
#
# Imported by peru from the app-tooling pattern `scratch-data`
# (https://github.com/tikitu/app-tooling). Never edit it here: the change
# belongs in app-tooling. docs/app-tooling/scratch-data/ says how to use it.
#
# Usage: scripts/tests/check-signing-test.sh
# Runs as it is in app-tooling too, from patterns/scratch-data/files/.
# Not covered: an app signed with a certificate but given an identifier-only
# requirement, since a test has no certificate to sign with.
set -euo pipefail

CHECK="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/check-signing.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
cd "$TMP"

ID="com.example.MyApp"

# bundle <path without .app> <bundle id>: makes it, unsigned.
bundle() {
	mkdir -p "$1.app/Contents/MacOS"
	cp /usr/bin/true "$1.app/Contents/MacOS/main"
	local plist="$1.app/Contents/Info.plist"
	plutil -create xml1 "$plist"
	plutil -insert CFBundleIdentifier -string "$2" "$plist"
	plutil -insert CFBundleExecutable -string main "$plist"
	plutil -insert CFBundlePackageType -string APPL "$plist"
}

# sign <path without .app> <requirement | default> [codesign options]
sign() {
	local app="$1.app" requirement="$2"
	shift 2
	if [ "$requirement" = default ]; then
		codesign --force --sign - "$@" "$app" 2>/dev/null
	else
		codesign --force --sign - -r="designated => $requirement" "$@" "$app" 2>/dev/null
	fi
}

make_app() { bundle "$1" "$2" && sign "$1" "$3"; }

PASSED=0
FAILED=0
# expect <description> <exit status> <text its output must have> <bundles...>
expect() {
	local description="$1" expected="$2" text="$3" status=0
	shift 3
	"$CHECK" "$@" >out 2>&1 || status=$?
	if [ "$status" = "$expected" ] && grep -qF -- "$text" out; then
		PASSED=$((PASSED + 1))
	else
		FAILED=$((FAILED + 1))
		echo "✗ $description: exit $status, expected $expected with \"$text\"" >&2
		sed 's/^/    /' out >&2
	fi
}

make_app real "$ID" "identifier \"$ID\""
make_app "real Scratch" "$ID.scratch" "identifier \"$ID.scratch\""
expect "real and scratch, each by its own id" 0 "✓ signing: real Scratch.app" real.app "real Scratch.app"
expect "the real app alone" 0 "✓ signing: real.app" real.app
make_app plain MyApp 'identifier "MyApp"'
expect "an id codesign prints without quotes" 0 "✓ signing: plain.app" plain.app

expect "an app signed with a certificate" 0 "TextEdit.app: identifier \"com.apple.TextEdit\" and anchor" \
	/System/Applications/TextEdit.app real.app

make_app hash "$ID" default
expect "the real app falls back to a cdhash" 1 "hash.app is another app to macOS with every build" hash.app "real Scratch.app"
make_app "hash Scratch" "$ID.scratch" default
expect "the scratch build falls back to a cdhash" 1 "hash Scratch.app is another app to macOS with every build" real.app "hash Scratch.app"

make_app same "$ID" "identifier \"$ID\""
expect "two apps with one requirement" 1 "same.app would pass for real.app" real.app same.app
expect "and the other way round" 1 "real.app would pass for same.app" real.app same.app

make_app inherits "$ID.scratch" "identifier \"$ID\""
expect "the scratch build has the real app's requirement" 1 "must have the requirement identifier \"$ID.scratch\"" real.app inherits.app
make_app wide "$ID" "identifier \"$ID\" or identifier \"$ID.scratch\""
expect "the scratch build meets the real app's requirement" 1 "real Scratch.app would pass for wide.app" wide.app "real Scratch.app"
make_app "wide Scratch" "$ID.scratch" "identifier \"$ID\" or identifier \"$ID.scratch\""
expect "the real app meets the scratch build's requirement" 1 "real.app would pass for wide Scratch.app" real.app "wide Scratch.app"

# macOS goes by the identifier in the signature. Here the Info.plist and the
# requirement say scratch, and the signature still says the real app.
bundle signedas "$ID.scratch"
sign signedas "identifier \"$ID.scratch\"" --identifier "$ID"
expect "a scratch build signed as the real app" 1 "signedas.app would pass for real.app" real.app signedas.app

# Embedded apps count as much as the app around them.
nested() { # <name> <bundle id> <requirement of the helper>
	bundle "$1" "$2"
	mkdir -p "$1.app/Contents/Library/LoginItems"
	make_app "$1.app/Contents/Library/LoginItems/Helper" "$2.helper" "$3"
	sign "$1" "identifier \"$2\""
}
nested outer "$ID" "identifier \"$ID.helper\""
expect "an embedded helper by its own id" 0 "LoginItems/Helper.app: identifier \"$ID.helper\"" outer.app "real Scratch.app"
nested outerhash "$ID" default
expect "an embedded helper falls back to a cdhash" 1 "Helper.app is another app to macOS" outerhash.app
bundle "outer Scratch" "$ID.scratch"
mkdir -p "outer Scratch.app/Contents/Library/LoginItems"
make_app "outer Scratch.app/Contents/Library/LoginItems/Helper" "$ID.helper" "identifier \"$ID.helper\""
sign "outer Scratch" "identifier \"$ID.scratch\""
expect "the scratch build embeds the real helper" 1 "would pass for outer.app/Contents/Library/LoginItems/Helper.app" outer.app "outer Scratch.app"

# No answer is not a pass.
bundle unsigned "$ID.scratch"
rm unsigned.app/Contents/MacOS/main
printf '#!/bin/sh\n' >unsigned.app/Contents/MacOS/main
chmod +x unsigned.app/Contents/MacOS/main
expect "an unsigned app" 1 "cannot read its signature" real.app unsigned.app
make_app damaged "$ID.scratch" "identifier \"$ID.scratch\""
plutil -insert Changed -bool YES damaged.app/Contents/Info.plist
expect "an app changed after signing" 1 "cannot tell whether damaged.app would pass for real.app" real.app damaged.app
expect "no such app" 1 "missing.app is not an app bundle" missing.app
expect "no arguments" 2 "Usage:"

echo "$PASSED passed, $FAILED failed"
[ "$FAILED" = 0 ]
