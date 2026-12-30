#!/usr/bin/env bash
#
# check-signing.sh — refuse built Mac apps that macOS would not keep apart, or
# would take for another app after the next build.
#
# Imported by peru from the app-tooling pattern `scratch-data`
# (https://github.com/tikitu/app-tooling). Never edit it here: the change
# belongs in app-tooling. docs/app-tooling/scratch-data/ says how to use it.
#
# Usage: scripts/check-signing.sh [--real <MyApp.app>] [--scratch <MyApp Scratch.app>]
#
# Either one alone, or both (each may be given more than once). Each app must
# be what it is given as:
#   --scratch  its bundle id ends ".scratch" and it has ScratchBuild = YES; an
#              app embedded in it has an id that ends ".scratch" or starts with
#              the scratch app's own id and a "." or "-". One without
#              ScratchBuild = YES is pointed out, not refused;
#   --real     neither, whatever the case of its id; nor has any app embedded
#              in it.
# macOS knows an app by its signature's designated requirement. Each app, and
# every app embedded in it, must have one that:
#   - is not a cdhash, which names that one build and no other;
#   - names the bundle's own CFBundleIdentifier, and is met by the bundle;
#   - signed ad hoc: is `identifier "<bundle id>"` and nothing else;
#     signed with a certificate: is more than that, since the certificate
#     belongs in it (codesign's default does this);
#   - nothing in another of the apps given meets: the scratch build must never
#     pass for the real app, nor the real app for the scratch build. (Two
#     helpers of one app may share an id.)
# Apps inside frameworks are taken for someone else's: listed, not checked.
# A signature that cannot be read or verified fails: it never counts as "does
# not meet it".
#
# Exit 0 when every app passes, 1 when any fails, 2 for a usage error.
set -euo pipefail

usage() { sed -n '3,34p' "$0" >&2; exit 2; }

FAILED=0
fail() { echo "✗ signing: $*" >&2; FAILED=1; }

plist_get() { plutil -extract "$2" raw -o - "$1/Contents/Info.plist" 2>/dev/null; }

# apps[i] is, or is embedded in, the app tops[i], which is argument number
# given[i] and has the role roles[i].
apps=()
tops=()
roles=()
given=()
argument=0
add() { apps+=("$1"); tops+=("$2"); roles+=("$3"); given+=("$argument"); }
[ $# -ge 1 ] || usage
while [ $# -gt 0 ]; do
	[ $# -ge 2 ] || usage
	case "$1" in
	--real) role=real ;;
	--scratch) role=scratch ;;
	*) usage ;;
	esac
	app="${2%/}"
	shift 2
	argument=$((argument + 1))
	[ -f "$app/Contents/Info.plist" ] || { fail "$app is not an app bundle"; continue; }
	add "$app" "$app" "$role"
	while IFS= read -r nested; do
		case "${nested#"$app/"}" in
		*.framework/*) echo "  signing: not checked, inside a framework: $nested" ;;
		*) add "$nested" "$app" "$role" ;;
		esac
	done < <(find "$app/Contents" -type d -name '*.app')
done
[ "$FAILED" = 0 ] || exit 1

# Is the bundle, by its Info.plist, the kind of build it is given as?
check_role() { # <app> <its bundle id> <the app it is in> <role>
	local app="$1" id="$2" top="$3" role="$4" top_id key lower
	key="$(plist_get "$app" ScratchBuild)" || key=""
	# As NSString.boolValue, by which ScratchBuild.isScratch reads it: a
	# Y or T, or a number that is not 0, after any spaces.
	if printf '%s\n' "$key" | grep -qE '^[[:space:]]*([YyTt]|[-+]?0*[1-9])'; then key=yes; else key=no; fi
	top_id="$(plist_get "$top" CFBundleIdentifier)" || top_id=""
	if [ "$role" = real ]; then
		lower="$(printf '%s' "$id" | tr '[:upper:]' '[:lower:]')"
		top_id="$(printf '%s' "$top_id" | tr '[:upper:]' '[:lower:]')"
		case "$lower" in
		*.scratch | "$top_id".scratch[.-]*) fail "$app is given as (part of) the real app, but its bundle id, $id, is a scratch build's" ;;
		esac
		[ "$key" = no ] ||
			fail "$app is given as (part of) the real app, but its Info.plist has ScratchBuild = YES"
	elif [ "$app" = "$top" ]; then
		case "$id" in
		?*.scratch) ;;
		*) fail "$app is given as a scratch build, but its bundle id, $id, does not end \".scratch\"" ;;
		esac
		[ "$key" = yes ] ||
			fail "$app is given as a scratch build, but its Info.plist has no ScratchBuild = YES"
	else
		case "$id" in
		?*.scratch | "$top_id"[.-]?*) ;;
		*) fail "$app is in a scratch build, but its bundle id, $id, neither ends \".scratch\" nor starts with $top_id and a \".\" or \"-\"" ;;
		esac
		[ "$key" = yes ] ||
			echo "  signing: $app has no ScratchBuild = YES in its Info.plist: if it is this project's own, it may open real data"
	fi
}

# The requirement of apps[i] is requirements[i]; empty if it has none to use.
requirements=()
for i in "${!apps[@]}"; do
	app="${apps[i]}"
	requirements[i]=""
	if ! id="$(plist_get "$app" CFBundleIdentifier)"; then
		fail "$app has no CFBundleIdentifier"
		continue
	fi
	check_role "$app" "$id" "${tops[i]}" "${roles[i]}"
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
	requirements[i]="$own"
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
	echo "✓ signing: ${roles[i]}: ${apps[i]}: ${requirements[i]}"
done
