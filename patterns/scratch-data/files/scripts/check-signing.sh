#!/usr/bin/env bash
#
# check-signing.sh — refuse built Mac apps that macOS would not keep apart, or
# would take for another app after the next build.
#
# Imported by peru from the app-tooling pattern `scratch-data`
# (https://github.com/tikitu/app-tooling). Never edit it here: the change
# belongs in app-tooling. docs/app-tooling/scratch-data/ says how to use it.
#
# Usage: scripts/check-signing.sh <MyApp.app> [<MyApp Scratch.app> ...]
#
# macOS knows an app by its signature's designated requirement. Each bundle
# given, and every app embedded in it, must have one that:
#   - is not a cdhash, which names that one build and no other;
#   - names the bundle's own CFBundleIdentifier, and is met by the bundle;
#   - signed ad hoc: is `identifier "<bundle id>"` and nothing else;
#     signed with a certificate: is more than that, since the certificate
#     belongs in it (codesign's default does this);
#   - nothing in another of the bundles given meets: the scratch build must
#     never pass for the real app, nor the real app for the scratch build.
#     (Two helpers of one app may share an id.)
# Apps inside frameworks are taken for someone else's: listed, not checked.
# A signature that cannot be read or verified fails: it never counts as "does
# not meet it".
#
# Exit 0 when every bundle passes, 1 when any fails, 2 for a usage error.
set -euo pipefail

usage() { sed -n '3,26p' "$0" >&2; exit 2; }
[ $# -ge 1 ] || usage

FAILED=0
fail() { echo "✗ signing: $*" >&2; FAILED=1; }

# apps[i] is, or is embedded in, argument number given[i].
apps=()
given=()
argument=0
for app in "$@"; do
	argument=$((argument + 1))
	app="${app%/}"
	[ -f "$app/Contents/Info.plist" ] || { fail "$app is not an app bundle"; continue; }
	apps+=("$app")
	given+=("$argument")
	while IFS= read -r nested; do
		case "${nested#"$app/"}" in
		*.framework/*) echo "  signing: not checked, inside a framework: $nested" ;;
		*)
			apps+=("$nested")
			given+=("$argument")
			;;
		esac
	done < <(find "$app/Contents" -type d -name '*.app')
done
[ "$FAILED" = 0 ] || exit 1

# The requirement of apps[i] is requirements[i]; empty if it has none to use.
requirements=()
for app in "${apps[@]}"; do
	requirements+=("")
	last=$((${#requirements[@]} - 1))
	if ! id="$(plutil -extract CFBundleIdentifier raw -o - "$app/Contents/Info.plist" 2>/dev/null)"; then
		fail "$app has no CFBundleIdentifier"
		continue
	fi
	if ! signature="$(codesign -d -vv "$app" 2>&1)" ||
		! own="$(codesign -d -r- "$app" 2>/dev/null)"; then
		fail "$app: cannot read its signature"
		continue
	fi
	# "# designated" is codesign's own default, "designated" one it was given.
	own="$(printf '%s\n' "$own" | sed -nE 's/^(# )?designated => //p')"
	if ! only_id="$(csreq -r="identifier \"$id\"" -t 2>/dev/null)" || [ -z "$only_id" ]; then
		fail "$app: cannot make a requirement of its bundle id, $id"
		continue
	fi
	case "$own" in
	"")
		fail "$app has no designated requirement"
		continue
		;;
	*'cdhash H"'*)
		fail "$app is another app to macOS with every build: its requirement is $own. Signing ad hoc, give codesign -r='designated => identifier \"$id\"' (docs/app-tooling/scratch-data/apply.md, step 3). If the project does that already, this build is from before: build it again"
		continue
		;;
	esac
	requirements[last]="$own"
	case "$signature" in
	*"Signature=adhoc"*)
		[ "$own" = "$only_id" ] ||
			fail "$app, signed ad hoc, must have the requirement $only_id, not $own"
		;;
	*)
		case "$own" in
		"$only_id") fail "$app is signed with a certificate its requirement does not name, so any app claiming $id would pass for it: sign it without -r" ;;
		*"$only_id"*) ;;
		*) fail "$app does not go by its own bundle id, $id: its requirement is $own" ;;
		esac
		;;
	esac
	codesign --verify -R="$own" "$app" 2>/dev/null ||
		fail "$app does not verify against its own requirement, $own"
done

# Every ordered pair from different arguments. codesign exits 3 for "a valid
# signature that does not meet the requirement"; anything else but 0 is no
# answer.
for i in "${!apps[@]}"; do
	[ -n "${requirements[i]}" ] || continue
	for j in "${!apps[@]}"; do
		[ "${given[i]}" != "${given[j]}" ] || continue
		status=0
		codesign --verify -R="${requirements[i]}" "${apps[j]}" 2>/dev/null || status=$?
		case "$status" in
		3) ;;
		0) fail "${apps[j]} would pass for ${apps[i]}: it meets ${requirements[i]}" ;;
		*) fail "cannot tell whether ${apps[j]} would pass for ${apps[i]}: codesign --verify exits $status" ;;
		esac
	done
done

[ "$FAILED" = 0 ] || exit 1
for i in "${!apps[@]}"; do
	echo "✓ signing: ${apps[i]}: ${requirements[i]}"
done
