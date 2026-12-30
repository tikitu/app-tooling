# pattern-imports changelog

## v0.14.0 (2026-12-30)

**Before the steps of any other entry, read "Updating" in
`docs/app-tooling/pattern-imports/README.md` again.** Until this release it
said to run the Verify of every pattern that changed. Do not: run the checks
that the entry names. A whole Verify can delete scratch data or launch a copy
of the real app.

**An update that fails puts `peru.yaml` back.** It used to leave the new
`rev:` in it, and the next update then refused to start. Nothing to do.

**Steps for projects made from the starter are now printed by the update.**
They were only in app-tooling's root `CHANGELOG.md`, which
`make app-tooling-update` does not show; from now on they are in this file.

A project made from the starter (it has a `build.sh` and a `Makefile` with
`make deps`), for this release:

- `build.sh` and `build-scratch` change as `scratch-data`'s entry says.
  Nothing more is needed for them.
- Optional, documentation only: copy the section "An ad hoc signature makes
  every build another app to macOS" from
  <https://github.com/tikitu/app-tooling/blob/main/starter/docs/gotchas.md>
  into the project's own `docs/gotchas.md`, anywhere in it, unless it is
  already there. If the section is not at that link, this is not released
  yet: take `starter/docs/gotchas.md` at the commit in the project's
  `peru.yaml` (`rev:`), from the app-tooling checkout or branch the update
  read (`git show <rev>:starter/docs/gotchas.md` there), or leave this out.
- Optional, from v0.12.0, where it was not printed: `make deps` refuses a
  Swift older than 6.4 (Xcode 27) with a message that says so, rather than
  failing deep in SwiftPM. It is `MIN_SWIFT` and its check in the `deps`
  target of
  <https://github.com/tikitu/app-tooling/blob/main/starter/Makefile>.

The README also says what to do when an update "would overwrite preexisting
files", how to follow a branch in a local checkout, and how to tell whether
the commit a project is at is published.

**A project made from the starter: `make release` can fail to link**, with
"Undefined symbols … opaque type descriptor for … popover". Debug builds are
fine, and `make check` made only those. The starter's action menu returned a
popover as a public `some View`; it is now inside a view modifier. To do:

1. In the project's `Makefile`, let `check` build release too, after the
   debug build, unless it already does:

   ```make
   	swift build --package-path $(PACKAGE) -c release $(SWIFT_PINNED)
   	@echo "✓ links (release)"
   ```

2. Run `make check`. If it exits 0, there is nothing to fix. If it names an
   opaque type descriptor, look for the `public` function in the shared
   package that returns the named modifier as `some View`. For the starter's
   that is `actionMenu` in `Packages/<App>Kit/Sources/UI/Action menu.swift`:
   take `actionMenu`, `ActionMenuPopover` and the `Optional` extension below
   it from
   <https://github.com/tikitu/app-tooling/blob/main/starter/Packages/StarterKit/Sources/UI/Action%20menu.swift>,
   keeping any parameters of the project's own. Give any other such function
   a private `ViewModifier` in the same way: the function returns
   `modifier(…)`, and only the modifier's `body` calls SwiftUI's. Then run `make check` again; any other failure is not this one.
3. Only if step 2 found something to fix, or this project fixed it before,
   and its `docs/gotchas.md` does not describe the trap yet: copy the section
   "A public `some View` around `popover` does not link in a release build"
   from
   <https://github.com/tikitu/app-tooling/blob/main/starter/docs/gotchas.md>
   into the project's `docs/gotchas.md`, naming the project's own function if
   it is not `actionMenu`.

Both links in these steps work once this is released. Before that, take the
files at the commit in the project's `peru.yaml` (`rev:`), from the
app-tooling checkout or branch the update read.

None of this launches the app.

## v0.2.0 (2026-10-20)

**Every project with Swift packages, starter or not: Xcode 27.** On
Xcode 27 (Swift 6.4) the Point-Free packages depend on
`swift-issue-reporting`, the new name of `xctest-dynamic-overlay`, and a
`Package.resolved` that still pins the old name fails to build with "an
out-of-date resolved file … dependencies were added:
'swift-issue-reporting'". Check each `Package.resolved` for
`xctest-dynamic-overlay`, then:

- If no `Package.swift` names `xctest-dynamic-overlay` (the package comes
  only through other dependencies), run `swift package resolve` in each
  package directory that has a `Package.resolved`. It adds the missing pin
  (at the newest version the other packages allow), drops the stale one,
  and leaves every other pin where it was. Do not use
  `swift package update`, which moves them all. Check with
  `git diff -- '*Package.resolved'` that the only changes are that swap and
  the `originHash` line, and build.
- If a `Package.swift` names it, change the dependency's URL to
  `https://github.com/pointfreeco/swift-issue-reporting`, `from: "2.1.0"`,
  and `package: "swift-issue-reporting"` on any `IssueReporting` product,
  then resolve as above.

An Xcode project's own `Package.resolved` (inside the `.xcodeproj` or
`.xcworkspace`) is resolved by opening it in Xcode 27, or with
`xcodebuild -resolvePackageDependencies`; that route has not been tried
yet, so check the diff the same way.

`make app-tooling-update` (and `app-tooling-check`) accept a tree whose
only change is to `reup:` in `peru.yaml`, so moving to a new release is:
set `reup:`, run the update, commit everything together. Before, the
update refused the edited `peru.yaml`, and the `reup:` change had to be
committed on its own first. Any other change to `peru.yaml` is still
refused, and so is any edited import. Nothing to do beyond taking the
update; the README's "Updating" section has the new steps.

## v0.1.0 (2026-10-05)

Agent instructions live in `AGENTS.md` only. A project that has a
`CLAUDE.md` moves its content into `AGENTS.md` and deletes it (`apply.md`,
step 5), since Claude Code reads `AGENTS.md` only when there is no
`CLAUDE.md`.

First version: `peru.yaml` pins app-tooling at one commit and imports each
pattern's files and docs; `mk/app-tooling.mk` provides `app-tooling-update`
and `app-tooling-check`. The update refuses while an imported file has been
changed in the project; the README says what to do instead (build on the
file without changing it; else change app-tooling; taking the file over is
the last resort), and there is deliberately no merge. Tried on a scratch clone of an existing iOS app,
including a tag moved upstream, a local edit to an imported file, a fresh
clone, and reading unpushed commits from a local checkout.
