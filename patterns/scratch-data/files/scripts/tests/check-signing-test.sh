#!/usr/bin/env bash
#
# check-signing-test.sh — tests for check-signing.sh, and for what
# `make run-scratch` refuses, on small bundles signed ad hoc in a temporary
# directory. They are never launched: `open` is replaced by a stub.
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

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CHECK="$ROOT/scripts/check-signing.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
cd "$TMP"

ID="com.example.MyApp"

# bundle <path without .app> <bundle id> [scratch]: makes it, unsigned; with
# "scratch", with ScratchBuild = YES.
bundle() {
	mkdir -p "$1.app/Contents/MacOS"
	cp /usr/bin/true "$1.app/Contents/MacOS/main"
	local plist="$1.app/Contents/Info.plist"
	plutil -create xml1 "$plist"
	plutil -insert CFBundleIdentifier -string "$2" "$plist"
	plutil -insert CFBundleExecutable -string main "$plist"
	plutil -insert CFBundlePackageType -string APPL "$plist"
	[ "${3:-}" != scratch ] || plutil -insert ScratchBuild -bool YES "$plist"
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

# <name> <bundle id> <requirement>
make_app() { bundle "$1" "$2" && sign "$1" "$3"; }
make_scratch() { bundle "$1" "$2" scratch && sign "$1" "$3"; }

PASSED=0
FAILED=0
# expect <description> <exit status> <text its output must have> <arguments...>
expect() {
	local description="$1" expected="$2" text="$3"
	shift 3
	expect_run "$description" "$expected" "$text" "$CHECK" "$@"
}
# The same for any command.
expect_run() {
	local description="$1" expected="$2" text="$3" status=0
	shift 3
	"$@" >out 2>&1 || status=$?
	if [ "$status" = "$expected" ] && grep -qF -- "$text" out; then
		PASSED=$((PASSED + 1))
	else
		FAILED=$((FAILED + 1))
		echo "✗ $description: exit $status, expected $expected with \"$text\"" >&2
		sed 's/^/    /' out >&2
	fi
}

make_app real "$ID" "identifier \"$ID\""
make_scratch "real Scratch" "$ID.scratch" "identifier \"$ID.scratch\""
expect "real and scratch, each by its own id" 0 "✓ signing: scratch: real Scratch.app" --real real.app --scratch "real Scratch.app"
expect "the real app alone" 0 "✓ signing: real: real.app" --real real.app
expect "the scratch build alone" 0 "✓ signing: scratch: real Scratch.app" --scratch "real Scratch.app"
make_app plain MyApp 'identifier "MyApp"'
expect "an id codesign prints without quotes" 0 "✓ signing: real: plain.app" --real plain.app
expect "an app signed with a certificate" 0 "TextEdit.app: identifier \"com.apple.TextEdit\" and anchor" \
	--real /System/Applications/TextEdit.app --scratch "real Scratch.app"

# Each app is the kind of build it is given as, even alone and well signed.
make_app takesid "$ID.scratch" "identifier \"$ID.scratch\""
expect "the real app has the scratch bundle id" 1 "takesid.app is given as (part of) the real app, but its bundle id" --real takesid.app
make_app takescase "$ID.Scratch" "identifier \"$ID.Scratch\""
expect "in another case" 1 "takescase.app is given as (part of) the real app, but its bundle id" --real takescase.app
expect "the real app is a scratch build" 1 "has ScratchBuild = YES" --real "real Scratch.app"
make_scratch takeskey "$ID" "identifier \"$ID\""
expect "the real app has ScratchBuild = YES" 1 "takeskey.app is given as (part of) the real app, but its Info.plist" --real takeskey.app
bundle takesword "$ID"
plutil -insert ScratchBuild -string True takesword.app/Contents/Info.plist
sign takesword "identifier \"$ID\""
expect "in another spelling that Swift reads as yes" 1 "takesword.app is given as (part of) the real app, but its Info.plist" --real takesword.app
bundle takesnumber "$ID"
plutil -insert ScratchBuild -string " +01" takesnumber.app/Contents/Info.plist
sign takesnumber "identifier \"$ID\""
expect "and as a number with a sign" 1 "takesnumber.app is given as (part of) the real app, but its Info.plist" --real takesnumber.app
bundle "nearly Scratch" "$ID.scratch"
plutil -insert ScratchBuild -string "0 1" "nearly Scratch.app/Contents/Info.plist"
sign "nearly Scratch" "identifier \"$ID.scratch\""
expect "a scratch build whose key Swift reads as no" 1 "Info.plist has no ScratchBuild = YES" --scratch "nearly Scratch.app"
expect "the scratch build has the real bundle id" 1 "does not end \".scratch\"" --scratch takeskey.app
expect "the scratch build has no ScratchBuild = YES" 1 "takesid.app is given as a scratch build, but its Info.plist" --scratch takesid.app
expect "the real app given as the scratch build" 1 "does not end \".scratch\"" --scratch real.app

make_app hash "$ID" default
expect "the real app falls back to a cdhash" 1 "hash.app is another app to macOS with every build" --real hash.app --scratch "real Scratch.app"
make_scratch "hash Scratch" "$ID.scratch" default
expect "the scratch build falls back to a cdhash" 1 "hash Scratch.app is another app to macOS with every build" --real real.app --scratch "hash Scratch.app"

make_app same "$ID" "identifier \"$ID\""
expect "two apps with one requirement" 1 "same.app would pass for real.app" --real real.app --real same.app
expect "and the other way round" 1 "real.app would pass for same.app" --real real.app --real same.app

make_scratch inherits "$ID.scratch" "identifier \"$ID\""
expect "the scratch build has the real app's requirement" 1 "must have the requirement identifier \"$ID.scratch\"" --real real.app --scratch inherits.app
make_app wide "$ID" "identifier \"$ID\" or identifier \"$ID.scratch\""
expect "the scratch build meets the real app's requirement" 1 "real Scratch.app would pass for wide.app" --real wide.app --scratch "real Scratch.app"
make_scratch "wide Scratch" "$ID.scratch" "identifier \"$ID\" or identifier \"$ID.scratch\""
expect "the real app meets the scratch build's requirement" 1 "real.app would pass for wide Scratch.app" --real real.app --scratch "wide Scratch.app"

# macOS goes by the identifier in the signature. Here the Info.plist and the
# requirement say one app, and the signature the other.
bundle "signedas Scratch" "$ID.scratch" scratch
sign "signedas Scratch" "identifier \"$ID.scratch\"" --identifier "$ID"
expect "a scratch build signed as the real app" 1 "signedas Scratch.app would pass for real.app" --real real.app --scratch "signedas Scratch.app"
expect "and alone" 1 "signedas Scratch.app does not verify against its own requirement" --scratch "signedas Scratch.app"
bundle signedas "$ID"
sign signedas "identifier \"$ID\"" --identifier "$ID.scratch"
expect "a real app signed as the scratch build" 1 "signedas.app does not verify against its own requirement" --real signedas.app

# Embedded apps count as much as the app around them.
# nested <name> <bundle id> <helper's bundle id> <helper's requirement | default> [scratch]
nested() {
	bundle "$1" "$2" "${5:-}"
	mkdir -p "$1.app/Contents/Library/LoginItems"
	bundle "$1.app/Contents/Library/LoginItems/Helper" "$3" "${5:-}"
	sign "$1.app/Contents/Library/LoginItems/Helper" "$4"
	sign "$1" "identifier \"$2\""
}
nested outer "$ID" "$ID.helper" "identifier \"$ID.helper\""
expect "an embedded helper by its own id" 0 "LoginItems/Helper.app: identifier \"$ID.helper\"" --real outer.app --scratch "real Scratch.app"
nested "outer Scratch" "$ID.scratch" "$ID.helper.scratch" "identifier \"$ID.helper.scratch\"" scratch
expect "a scratch helper, .scratch last" 0 "✓ signing: scratch: outer Scratch.app/Contents/Library" --real outer.app --scratch "outer Scratch.app"
nested "within Scratch" "$ID.scratch" "$ID.scratch.helper" "identifier \"$ID.scratch.helper\"" scratch
expect "a scratch helper, named under the scratch app" 0 "✓ signing: scratch: within Scratch.app/Contents/Library" --real outer.app --scratch "within Scratch.app"
nested "dashed Scratch" "$ID.scratch" "$ID.scratch-LoginHelper" "identifier \"$ID.scratch-LoginHelper\"" scratch
expect "a scratch helper, named with a dash" 0 "✓ signing: scratch: dashed Scratch.app/Contents/Library" --real outer.app --scratch "dashed Scratch.app"
bundle "keyless Scratch" "$ID.scratch" scratch
mkdir -p "keyless Scratch.app/Contents/Library/LoginItems"
make_app "keyless Scratch.app/Contents/Library/LoginItems/Helper" "$ID.helper.scratch" "identifier \"$ID.helper.scratch\""
sign "keyless Scratch" "identifier \"$ID.scratch\""
expect "a scratch helper without ScratchBuild = YES is pointed out" 0 "Helper.app has no ScratchBuild = YES" --scratch "keyless Scratch.app"
nested outerhash "$ID" "$ID.helper" default
expect "an embedded helper falls back to a cdhash" 1 "Helper.app is another app to macOS" --real outerhash.app
nested "borrows Scratch" "$ID.scratch" "$ID.helper" "identifier \"$ID.helper\"" scratch
expect "the scratch build embeds the real helper" 1 "would pass for outer.app/Contents/Library/LoginItems/Helper.app" --real outer.app --scratch "borrows Scratch.app"
expect "and alone" 1 "neither ends \".scratch\" nor starts with $ID.scratch" --scratch "borrows Scratch.app"
nested lends "$ID" "$ID.helper.scratch" "identifier \"$ID.helper.scratch\""
expect "the real app embeds the scratch helper" 1 "Helper.app is given as (part of) the real app" --real lends.app
nested lendsunder "$ID" "$ID.scratch.helper" "identifier \"$ID.scratch.helper\""
expect "and one named under the scratch app" 1 "Helper.app is given as (part of) the real app" --real lendsunder.app
nested lendsdashed "$ID" "$ID.scratch-LoginHelper" "identifier \"$ID.scratch-LoginHelper\""
expect "and with a dash" 1 "Helper.app is given as (part of) the real app" --real lendsdashed.app

# Two helpers of one app may share an id.
bundle twins "$ID"
mkdir -p twins.app/Contents/Frameworks
make_app "twins.app/Contents/Frameworks/Helper GPU" "$ID.helper" "identifier \"$ID.helper\""
make_app "twins.app/Contents/Frameworks/Helper Renderer" "$ID.helper" "identifier \"$ID.helper\""
sign twins "identifier \"$ID\""
expect "two helpers of one app with one id" 0 "twins.app/Contents/Frameworks/Helper GPU.app: identifier" --real twins.app --scratch "real Scratch.app"

bundle framed "$ID"
mkdir -p framed.app/Contents/Resources/Kit.framework
make_app framed.app/Contents/Resources/Kit.framework/Updater org.example.updater default
sign framed "identifier \"$ID\""
expect "an app inside a framework is listed, not checked" 0 \
	"not checked, inside a framework: framed.app/Contents/Resources/Kit.framework/Updater.app" --real framed.app

# No answer is not a pass.
bundle unsigned "$ID.scratch" scratch
rm unsigned.app/Contents/MacOS/main
printf '#!/bin/sh\n' >unsigned.app/Contents/MacOS/main
chmod +x unsigned.app/Contents/MacOS/main
expect "an unsigned app" 1 "cannot read its signature" --real real.app --scratch unsigned.app
make_scratch damaged "$ID.scratch" "identifier \"$ID.scratch\""
plutil -insert Changed -bool YES damaged.app/Contents/Info.plist
expect "an app changed after signing" 1 "cannot tell whether damaged.app would pass for real.app" --real real.app --scratch damaged.app
expect "no such app" 1 "missing.app is not an app bundle" --real missing.app
expect "no arguments" 2 "Usage:"
expect "an app without its role" 2 "Usage:" real.app
expect "a role without its app" 2 "Usage:" --real real.app --scratch

# `make run-scratch`: the same check, also where there is no real app to
# compare with.
mkdir bin
printf '#!/bin/sh\necho "stub open: $*"\n' >bin/open
chmod +x bin/open
ln -s "$ROOT/scripts" scripts
ln -s "$ROOT/mk" mk
printf 'SCRATCH_BUILD := built\nbuilt:\ninclude mk/scratch-data.mk\n' >Makefile
run_scratch() { env PATH="$TMP/bin:$PATH" make run-scratch "$@"; }
expect_run "run-scratch, beside the real app" 0 "stub open: -g -n real Scratch.app" \
	run_scratch APP=real.app "SCRATCH_APP=real Scratch.app"
expect_run "run-scratch, the real app not built" 0 "stub open: -g -n real Scratch.app" \
	run_scratch APP=notbuilt.app "SCRATCH_APP=real Scratch.app"
expect_run "run-scratch, the real app's id, the real app not built" 2 "not launching takeskey.app" \
	run_scratch APP=notbuilt.app SCRATCH_APP=takeskey.app
expect_run "run-scratch, a cdhash" 2 "not launching hash Scratch.app" run_scratch "SCRATCH_APP=hash Scratch.app"
expect_run "run-scratch, an old build of the real app" 2 "build it again" \
	run_scratch APP=hash.app "SCRATCH_APP=real Scratch.app"
expect_run "run-scratch, the real app" 2 "is not a scratch build" run_scratch APP=real.app SCRATCH_APP=real.app

echo "$PASSED passed, $FAILED failed"
[ "$FAILED" = 0 ]
