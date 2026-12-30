# Changelog

What changed in each release of app-tooling. Each pattern has its own
`CHANGELOG.md` with what a project must do to catch up; this file is the
summary. How to make a release is in [`RELEASING.md`](RELEASING.md).

## v0.14.0 (2026-12-30)

- **scratch-data: an ad hoc build stays the same app to macOS after the next
  build, and the scratch build is never the real app.** Both are signed with
  a requirement on their own bundle id, so Open Recent is no longer lost at
  every build, and a new `scripts/check-signing.sh` fails the build if either
  is given the other's identity or could pass for it. **A Mac project with scratch-data must change how
  it signs its real app**, or `make build-scratch` and `make run-scratch`
  refuse: the steps are in the pattern's changelog. Not for builds signed
  with a certificate. **If the update stops with "would overwrite preexisting
  files" and `scripts/check-signing.sh`**, the project has one of its own:
  `git checkout peru.yaml`, delete that file and what runs it, commit only
  that, set `reup:` again if you had changed it, and update.
- **mac-install: `make install` refuses a scratch build**, and an app that is
  not `MAC_INSTALL_BUNDLE_ID`. Check that the variable is right.
- **The starter's `build.sh` and `build-scratch`** do this. Steps for
  projects made from the starter are from now on in `pattern-imports`'
  changelog, which `make app-tooling-update` prints; this file it does not.
- **The starter's release build links again, and `make check` makes one.**
  The action menu's popover had a type that a release build could not link;
  debug builds were fine, so nothing showed it. An app made from the starter:
  let its `check` build release too, and if that fails to link, make the same
  change (the steps are in `pattern-imports`' changelog).

## v0.13.0 (2026-12-09)

- **mac-dist: a release asks for the signing key once.** `make
  signing-keychain-setup` puts the Developer ID in a keychain of its own,
  where `codesign` may use it without asking; a release then locks it,
  asks for its password once in a dialog, signs everything, and locks it
  again. A project whose `MAC_DIST_SIGN_NESTED` signs: make it depend on
  `lock-keychain` and lock on failure, and sign anything else it releases
  there too (the pattern's changelog). Without the keychain nothing
  changes.

## v0.12.0 (2026-12-09)

- **mac-dist: `make dist` refuses a checkout with changed or untracked
  files**, which it used to sign, notarize and label with the tag.
  Git-ignored files do not count. A project with mac-dist: check that its
  release build leaves `git status --porcelain` empty, and add whatever it
  lists to `.gitignore` (the pattern's changelog).
- **homebrew-cask: `make bump-cask` pulls the tap before looking for the
  cask**, so the first bump after a new cask is merged into the tap no
  longer fails. Nothing to do.
- **The starter says it needs Xcode 27 (Swift 6.4), and `make deps`
  checks.** Since it moved to `swift-issue-reporting` (v0.1.0: "builds
  with Xcode 27"), an older toolchain fails deep in SwiftPM: it reads the
  Point-Free packages' older manifests, which name `xctest-dynamic-overlay`,
  and finds two packages declaring `IssueReporting`. The README still said
  Swift 6.2. A project made from the starter: the same `MIN_SWIFT` check in
  its `deps` target, and the README line, if it wants the clearer failure.

## v0.11.0 (2026-11-27)

- **New pattern `mac-dist`**: the starter's `make dist`, `make
  github-release` and `make notary-setup`, moved into `mk/mac-dist.mk`.
  `notary-setup` takes an App Store Connect team API key as well as an
  Apple Account; nested code is signed first by a target the project names
  as `MAC_DIST_SIGN_NESTED`. A project with the starter's release targets
  in its `Makefile`: follow `patterns/mac-dist/apply.md`, which replaces
  them.
- **New pattern `homebrew-cask`**, from the inbox item "A cask in a private
  tap": `make bump-cask` points a cask in a private tap at the published
  release, the install steps include Homebrew 7's `brew trust`, and
  `tap/` has the `gh` download strategy for the tap. A project with a
  hand-copied `bump-cask.sh`: follow `patterns/homebrew-cask/apply.md`.
- **The starter takes `mac-dist`**: its release targets are now
  `mk/mac-dist.mk`. Nothing for an existing project to do beyond the
  above.

## v0.10.1 (2026-11-16)

- **scratch-data: iOS device builds could get an empty display name**
  (patch). With no unconditional display name on the target, v0.10.0's
  simulator-only `CFBundleDisplayName` left device and Mac builds with
  `""`. A project that followed v0.10.0 with an iOS app: check a device
  build's `CFBundleDisplayName`, and if it is empty set
  `INFOPLIST_KEY_CFBundleDisplayName` to the real name (the pattern's
  changelog).

## v0.10.0 (2026-11-15)

- **Breaking: scratch is a separate build, "MyApp Scratch", never a launch
  flag** (scratch-data, scratch-look, command-inbox). A scratch build is its
  own app: bundle id `<id>.scratch`, an icon banded when it is built, the
  Info.plist key `ScratchBuild = YES`, no iCloud; it always opens scratch
  data, and the real build never does. On iOS every simulator build is a
  scratch build. `--scratch-database` and scratch-look's `ScratchDockIcon`
  are removed. New: `ScratchBuild.isScratch` (scratch-data's
  `ScratchBuild.swift`, a new import), which every scratch check uses;
  `scripts/make-scratch-app.sh`, which makes the scratch app of a
  `build.sh` app, embedded helpers included; scratch-look's
  `ScratchMenuBarBadge` for menu-bar apps; `make-scratch-icon.py` reads
  `.iconset`s. **The real build's bundle id, container and data location
  must not change**: an unsandboxed app keys the scratch build's data
  directory on its bundle id and leaves the real one where it is, and gives
  every App Group id and defaults suite named in code `.scratch` in the
  scratch build (unsandboxed, its entitlements do not keep it out of the
  real build's). A project
  with these patterns: follow the steps in scratch-data's changelog, then
  scratch-look's and command-inbox's.
- **command-inbox: each project uses its own named iOS simulator**, through
  the new `scripts/ios-sim-udid.sh <name> [<device type>]`: found by exact
  name (booted first), made on the newest iOS runtime if missing, never a
  device type's own name. `make ios-run` and the sender's `--udid` both
  take it. A project with an iOS app: update, then name its simulator after
  itself and use the script (the pattern's changelog). Mac-only projects:
  nothing to do.
- **scratch-look: the strip no longer turns the title bar yellow.**
  Arrives with the update.
- **The starter takes scratch-data and scratch-look through peru**: its
  `make run-scratch` builds and launches "Starter Scratch"
  (`org.example.starter.scratch`), with a banded icon and the strip.

## v0.9.0 (2026-11-14)

- **command-inbox: `command-inbox-send.sh --udid <id>`** sends to a named
  simulator, rather than `booted`, which picks one when several are booted.
  A project with an iOS app: update, and pass the UDID from its simulator
  send path; see the pattern's changelog.

- **scratch-look is expected of every app with `scratch-data`**: adopt it,
  or decline it in `app-tooling.toml` with the reason. A project that has
  it need do nothing.

- **scratch-look: a Mac scratch run's Dock icon gets the caution band**,
  through the new `ScratchDockIcon.apply(isScratch:)`, so a scratch run of
  the real build is told apart in the Dock and app switcher too. A project
  with the pattern: update, and add the call at launch; see the pattern's
  changelog.

## v0.8.0 (2026-11-09)

- **instruments-profiling: `profile-mac.sh` attaches to the app it launched
  itself**, rather than `xctrace --launch` (which refused the app as
  "ambiguous" or launched another copy when one of the same name is
  installed), and profiles the build as signed, rather than an ad-hoc copy
  that a sandboxed app's container would not admit. Allocations and Leaks
  need `get-task-allow` in the build's own entitlements. A project with the
  pattern: update; see the pattern's changelog.

## v0.7.0 (2026-11-02)

- **New pattern `event-feed`**, documents only: an app projects the events
  it has in effect into an append-only feed file in a shared App Group,
  through app-utils' `EventFeed` 0.6.0, for another app's timeline. Only
  frozen columns go in, built from rows read back from the store; `add`
  after every write and at launch; `retract`, `replace` and `restore` only
  from the call sites that remove (undo handlers included), after the
  store's write; never a retraction by comparing the feed with the store;
  a settings diagnostic that acts only when the owner presses; the group
  on the iOS target only, and never opened from scratch data or without
  the entitlement. A project that wants to feed: follow
  `patterns/event-feed/apply.md`, copying `feed-template.md` to
  `docs/feed.md`.
- **New pattern `event-log`**, documents only: conventions for an app whose
  data is a record of what happened. Every event row has `occurredAt`,
  `recordedAt` and the time zone it was recorded in, which decides its
  day; the log is append-only, a mistake corrected by a retraction row and
  only the note edited in place; timestamps are SQLiteData's default
  ISO-8601 text; definitions people edit are an identity table plus
  versions; enum values are never `CHECK`ed; and the schema stays within
  what SQLiteData's CloudKit sync allows. A project with event tables:
  follow `patterns/event-log/apply.md`, which first asks whether the
  tables hold real data (change the creating migration in place if not;
  add a migration and a retractions table if so).
- **`sync-configuration`: the signature check is strict by default.** A
  sync build must be on Production, and no extension of it may have an
  iCloud entitlement, unless the project opts out with
  `SYNC_ALLOW_DEVELOPMENT = yes` (`--allow-development`) or
  `SYNC_ALLOW_EXTENSION_ICLOUD = yes` (`--allow-extension-icloud`). A
  project pinned to Development, or with an extension that uses iCloud,
  must set the opt-out and record it in `app-tooling.toml`
  (`patterns/sync-configuration/CHANGELOG.md`).
- **Bottom bars go in the stack, not `safeAreaInset`** (`SWIFTUI-RULES.md`
  §2.6). `.safeAreaInset(edge: .bottom)` lets content run under the bar and
  relies on scroll views to inset themselves; the panes of `HSplitView`,
  `VSplitView` and `NavigationSplitView` never do, so the last row scrolled to the end sits under the
  bar. The starter's main window now stacks its status bar below the
  content, after a `Divider()`, and `starter/docs/gotchas.md` says why. A
  project made from the starter: find bottom bars attached with
  `safeAreaInset` or `safeAreaBar` over anything that scrolls, especially a
  split view, and move them into the stack; then scroll a list to its end
  on screen and check its last row clears the bar.
- **New pattern `mac-install`**: `make install` builds the Mac app with a
  date-and-time build number, quits a running copy by path, replaces the
  one in `/Applications`, registers it with LaunchServices and restarts it
  if it was running; it warns when the build number has not risen. `make
  mac-stale-registrations` lists other registrations of the bundle id. The
  README gives the order in which to clear icon caches when the Dock keeps
  an old icon. A project with its own `install` target: follow
  `patterns/mac-install/apply.md`, which replaces it.

## v0.6.0 (2026-10-24)

- **`sync-configuration`: every built app is checked from its signature.**
  `scripts/check-sync-configuration.sh` passes only a scratch build with no
  iCloud entitlement anywhere, or a sync build signed for the environment
  it declares; `--expect production` refuses anything else on a TestFlight
  archive. Simulator builds are read from their linked entitlements. Its
  tests run with `make sync-check-test`. `apply.md` now also covers an
  Xcode project without XcodeGen or `build.sh`. To take it: steps 6, 8 and
  9 of `patterns/sync-configuration/apply.md`
  (`patterns/sync-configuration/CHANGELOG.md`).
- **`testflight`: `TESTFLIGHT_ARCHIVE_CHECK`** runs a project's own check
  on the archived app before anything is sent. Nothing to do unless the
  project checks its archives (`patterns/testflight/CHANGELOG.md`).
- **New pattern `scratch-look`** (requires `scratch-data`): a scratch
  build's icon gets a caution band (`scripts/make-scratch-icon.py`, run by
  hand, output committed) and windows on scratch data a caution strip
  (`ScratchDataBanner.swift`, imported into a directory the project
  chooses). To adopt: follow `patterns/scratch-look/apply.md`.
- **`scratch-data`: a sandboxed app cannot pass `--scratch-database` on.**
  The README now says that `NSWorkspace.OpenConfiguration` arguments and
  environment are ignored when the launching app is sandboxed, so a helper
  or second app launched from a scratch run starts on real data. A project
  that has the pattern: check that its app never launches another app or
  helper whose default is real data (`patterns/scratch-data/CHANGELOG.md`).
- **New pattern `command-inbox`**, from the starter's command inbox and the
  apps that copied it: a script drives the running app through the same
  `perform` its controls use, and reads back what each command did. The
  runner and strict decoding are app-utils' `CommandInbox` library
  (app-utils 0.4.0); the inbox directory comes from `--commands
  <dir>`, outside any container (a sandboxed app opens it with one
  temporary exception), so a terminal never raises the "data from other
  apps" prompt. A project with a copy of the starter's inbox: follow
  `patterns/command-inbox/apply.md` and delete the copy.
- **The starter takes `command-inbox`** in place of its own copy, and its
  inbox moves out of the container to
  `~/Library/Caches/Starter-scratch/Commands` (`--commands`, with a sandbox
  temporary exception), so `send-commands.sh` no longer touches the
  container. A project made from the
  starter has the old copy: follow `patterns/command-inbox/apply.md`.
- **`scratch-data`: `SCRATCH_ARGS`**, more launch arguments for `make
  run-scratch` (such as `--commands <dir>`). Nothing to do unless wanted
  (`patterns/scratch-data/CHANGELOG.md`).
- **`instruments-profiling`: four failures that looked like success, and a
  disk-filling hang.** `profile-compare.sh` exits non-zero when a build has
  no traces, and stops at the first refused run; `profile-mac.sh` stops the
  instruments service its own recording started, which after a hang had
  gone on writing a 72 GB staging file; `trace-compare.py`
  measures traces without hitches tables; `trace-query.py profile` counts
  samples with an empty stack. New: `--instruments` and `make profile
  INSTRUMENTS=` for the light instrument set. Take the update; nothing else
  (`patterns/instruments-profiling/CHANGELOG.md`).
- **The starter's `make screenshot` could photograph another checkout's
  app.** It found the window by the app's name, which a build in another
  worktree shares. It now takes the window of this checkout's build, by
  absolute path and pid (`scripts/window-id.swift --pid`). A project made from
  the starter replaces its `screenshot` target and `scripts/window-id.swift`
  with the starter's; one whose own `screenshot` or `quit-running` matches
  `$(APP)` by a relative path, or signals or quits by bundle id, has the same
  hazard and should match `$(abspath $(APP))` and act by pid.

## v0.5.1 (2026-10-22)

- **`build-warnings`: the App Intents skip can be set per target**, so a
  project with App Intents can still drop the `Metadata extraction
  skipped` warning from its extensions and test bundles; the check then
  fails `make` when a skipped target compiles App Intents code. Take the
  update; to use it, `apply.md` step 4 (`patterns/build-warnings/CHANGELOG.md`).
- **`build-warnings`: its App Intents check could stop `make` for a skip
  that was not there**, in a project that holds another importing the
  pattern, or whose `scripts/` is `Scripts/`, once it had App Intents
  code. Take the update; nothing else (`patterns/build-warnings/CHANGELOG.md`).
- **The starter takes `build-warnings`**, so its `make test` no longer
  prints the two `IssueReportingTestSupport` `ld` warnings. Without the App
  Intents skip: its one xcodebuild, of the shared package's library
  targets, does not print that warning. A project made from the starter
  adopts the pattern by its `apply.md`.

## v0.5.0 (2026-10-21)

- **New pattern `build-warnings`.** `mk/build-warnings.mk` exports
  `OMIT_DYNAMIC_TEST_SUPPORT=1`, removing swift-issue-reporting's
  `IssueReportingTestSupport` `ld` warnings (needs xctest-dynamic-overlay
  ≥ 1.11.0 or swift-issue-reporting 2.x), and stops every `make` run while
  `LM_SKIP_METADATA_EXTRACTION` and App Intents code are both in the
  project. A project with no App Intents may then set that skip, removing
  Xcode's "Metadata extraction skipped" warning. To adopt: follow
  `patterns/build-warnings/apply.md`.

## v0.4.0 (2026-10-20)

- **`testflight`: development installs can refuse real-data devices.**
  `mk/testflight.mk` has `testflight-device-guard`, which refuses a device
  in `TESTFLIGHT_ONLY_DEVICES`. Name the devices and add
  `$(TESTFLIGHT_DEVICE_GUARD)` to the install target's prerequisites,
  replacing any guard of the project's own
  (`patterns/testflight/CHANGELOG.md`).
- **The starter: a sandboxed `WKWebView`.** A new rule,
  `web-process-termination`, requires every `WKNavigationDelegate` to fail
  its waiting load when the page process dies, and `docs/gotchas.md` has
  three new traps: the `network.client` entitlement a sandboxed web view
  needs, that dying page process, and `Bundle.module`'s fallback to the
  build folder. Nothing to do; a project made from the starter that uses
  WebKit may copy the rule (`rules/`, `rule-tests/`) and the gotchas.

## v0.3.0 (2026-10-20)

- **`scratch-data`: `quit-running` could quit the real app**, matching a
  relative `$(APP)` that the real app's path also contains, then quitting
  by bundle id. It now quits only this checkout's build, by absolute path
  and pid. Update the pattern; delete any workaround (a target-specific
  absolute `APP` and empty `BUNDLE_ID`) and its recorded deviation
  (`patterns/scratch-data/CHANGELOG.md`). **The starter's own
  `quit-running`** had the same hazard and is fixed the same way; a project
  made from the starter replaces its copy.

- **`instruments-profiling`: `profile-mac.sh`** reports what xctrace
  launched and stops at once if it is a different copy of the app, kills
  only the process it launched (by pid), and no longer leaks its
  multi-gigabyte staging files after a recording that hung. Update the
  pattern, then delete the `instruments*.ktrace` files in `$TMPDIR` that
  earlier runs left and nothing holds open
  (`patterns/instruments-profiling/CHANGELOG.md`).

## v0.2.0 (2026-10-20)

- **The starter's `Makefile`** says where a release's `NOTES_FILE` goes:
  outside the worktree, not in `dist/`, which `make dist` deletes first.
  Nothing to do; a project made from the starter may copy the comment.
- **`scratch-data`**, a new pattern: `mk/scratch-data.mk` with
  `make run-scratch` (the Mac app in the background on scratch data,
  `--scratch-database`) and `make scratch-reset`, taken from the starter.
  `scratch-reset` now refuses a directory whose name lacks `scratch`. A
  project with its own copies of these targets replaces them
  (`patterns/scratch-data/CHANGELOG.md`). **At this release the starter
  takes it too**, in place of its own `run-scratch`, `scratch-reset` and
  `quit-running`; until then it keeps its own.
- **`sync-configuration`**, a new pattern for apps that sync through
  CloudKit: iCloud entitlements only in `<Target>-iCloud.entitlements`,
  used only by signed builds; `scripts/stamp-sync-configuration.sh` writes
  `<App>SyncEnabled` and `<App>CloudKitEnvironment` from them;
  `make testflight-check-environment`; and app-utils'
  `CloudKitSyncConfiguration` library (`SyncConfiguration`,
  `CloudKitEnvironment.Check`) in place of an app's own. Needs app-utils
  0.3.0 or later. A project with hand-made versions follows
  `apply.md`, and asks its owner what an unmarked metadatabase belongs to
  (`patterns/sync-configuration/CHANGELOG.md`).
- **Xcode 27, for every project, not only the starter.** A
  `Package.resolved` that pins `xctest-dynamic-overlay` fails to resolve,
  because Point-Free packages now depend on `swift-issue-reporting`. A
  project that gets it only through other packages runs
  `swift package resolve` in each package, which swaps that one pin and
  moves no other (not `swift package update`); one whose `Package.swift`
  names it changes the manifest as the starter did (v0.1.0, below). The
  steps are in `pattern-imports`' changelog, which every project's next
  update prints.
- **`pattern-imports`**: `make app-tooling-update` accepts an uncommitted
  change to `reup:` in `peru.yaml`, and nothing else, so a project moves to
  a new release by setting `reup:` and running the update, with no
  separate commit for the `reup:` edit. Nothing to do beyond taking the
  update.

## v0.1.0 (2026-10-05)

The first release.

- **Patterns** (`patterns/`): conventions packaged to be applied to
  existing projects and kept up to date there. Projects import them with
  peru, pinned at one commit of app-tooling (following a release tag or a
  branch), and record their own choices in `app-tooling.toml`.
- **`pattern-imports`**, the pattern every project takes first:
  `peru.yaml`, `mk/app-tooling.mk` (`make app-tooling-update`,
  `make app-tooling-check`), and the manual for all of the above.
- **Inbox** (`inbox/`): where improvements found in other projects wait to
  become patterns.
- **`git-commit-stamp`**, the first pattern: builds record their commit;
  `make ios-device-which` reads back which commit is on a phone.
- **`testflight`**: `make testflight-validate` and `make testflight-upload`
  send the iOS app to App Store Connect from a clean commit, with the
  commit count as the build number. Its README explains why distribution
  signing moves a CloudKit app to the Production environment.
- **`privileged-helper`**: a Mac app runs one command as root through a
  launchd daemon in its bundle (`SMAppService.daemon`), allowed once,
  instead of the password dialog every time. Documents only: the shape
  of the code, the traps, and what was found about trust.
- **`instruments-profiling`**: headless Instruments profiling of a Mac app.
  `make profile` records any template while a scenario runs, on a re-signed
  copy of the app and a copy of its data, refusing builds that can sync and
  checking which process it traced; `trace-query.py` reads traces as text
  (delays in Instruments' own categories, profiles, SwiftUI updates and
  their causes, memory); `profile-compare.sh` and `trace-compare.py` compare
  builds. A guide to the method, and a short skill.
- **The starter** takes `pattern-imports` and `git-commit-stamp` through
  peru, and stamps its Mac builds with their commit.
- **The starter's commands are `async`.** `AppModel.perform(_:)` and the
  command inbox can wait for a command (Touch ID, a dialog, a helper
  process) and report its outcome; the inbox file is taken before its
  commands run, so a second notification cannot run it twice. Controls
  still call `attempt(_:)` without awaiting: it starts the command with
  `Task.immediate`, so one that does not wait has finished when it returns.
  Nothing for an existing project to do; one that wants the same follows
  the starter's `AppModel`, `CommandInbox` and `docs/commands.md`.
- **The starter builds with Xcode 27.** Its packages depended on
  `xctest-dynamic-overlay`, which every Point-Free package has replaced with
  `swift-issue-reporting` 2.x, so the pinned `Package.resolved` no longer
  resolved. A project made from the starter changes the same in both
  `Package.swift` files (the URL to
  `https://github.com/pointfreeco/swift-issue-reporting`, `from: "2.1.0"`,
  and `package: "swift-issue-reporting"` on the `IssueReporting` product),
  then runs `make update-pins`.
