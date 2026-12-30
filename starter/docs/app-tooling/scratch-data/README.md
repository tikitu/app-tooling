# scratch-data

An agent can launch the app, drive it and look at it without ever touching
the real data, because what it launches is **another app**: the scratch
build, "MyApp Scratch", which always opens scratch data. `make run-scratch`
builds and starts it, in the background; `make scratch-reset` throws its
data away.

## The problem

An agent checking a change has to run the app, and the app opens the real
database. Whatever the check does (adds rows, runs a migration, deletes
something to see the empty state) happens to real data. If the app syncs,
it happens to every device. And `open` brings an already running copy to
the front, on whatever data that copy has, so even "launch a fresh build"
is not what it looks like.

A launch flag that switches the real app to scratch data (this pattern's
`--scratch-database`, until it was removed) fails open: launched without it,
by a person, an `open` or another app, the same binary is on real data,
looking exactly like a scratch run. Nobody can tell from the app which one
they have, and an agent that thinks it is on scratch data may delete things.

## What it does

**Scratch is a property of the build, never of a launch.** A scratch build
is its own app:

- named "MyApp Scratch", with bundle id `<real id>.scratch`;
- with an icon carrying the caution band, set when it is built
  ([`scratch-look`](https://github.com/tikitu/app-tooling/tree/main/patterns/scratch-look));
- with the Info.plist key `ScratchBuild = YES`;
- with no iCloud, nor any other entitlement only a provisioning profile
  grants;
- known to macOS by its own bundle id, the same after every build
  ([below](#an-identity-that-lasts-and-is-never-the-real-apps)).

A scratch build has no real mode, and a real build has no scratch mode.
Because the bundle id differs, a sandboxed scratch build has a container,
database and user defaults of its own without a line of code; an
unsandboxed one keys its data directory on the bundle id. **The real
build's bundle id, container and data location never change.**

The pattern supplies:

- **`ScratchBuild.swift`**: `ScratchBuild.isScratch`, read from the
  Info.plist key, for the Mac and iOS alike. Every check the app makes
  (the banner, starting sync, a command inbox) uses it.
- **`scripts/make-scratch-app.sh`**, for an app a script bundles
  (`build.sh`): makes the scratch app from the real one, as above, with its
  icon banded by scratch-look's `make-scratch-icon.py`, the entitlements
  made fit for an ad hoc signature (App Groups given `.scratch`), signed
  with a requirement on its own id, and the
  same done to every app embedded in it (a login item, a menu-bar helper).
  It refuses an app that embeds app extensions, XPC services or apps inside
  frameworks, which it cannot make scratch yet, and an icon in an asset
  catalog, which it cannot band. An Xcode app uses a build configuration
  instead (`apply.md`).
- **`scripts/check-signing.sh [--real <MyApp.app>] [--scratch <MyApp
  Scratch.app>]`**: fails unless each is what it is given as, macOS will know
  it again after the next build, and neither passes for the other. The
  project runs it at the end of each target that builds one of them;
  `make-scratch-app.sh` and `make run-scratch` run it too.
- **`mk/scratch-data.mk`**:
  - **`make run-scratch`**: builds the scratch app, quits the copy of it
    from this checkout if it is running, and launches it behind whatever has
    focus (`open -g`), so it works while someone uses the machine. It
    refuses a bundle that is not a scratch build or fails
    `check-signing.sh` (compared with the real app, if that is built). It
    quits only processes
    started from this checkout's bundle, by absolute path, each by its pid,
    never by bundle id.
  - **`make scratch-reset`**: quits it and deletes the scratch data
    directory and defaults. It refuses a directory or defaults domain that
    does not name the scratch bundle id, so an empty or mistyped variable
    cannot become `rm -rf` of the real data or `defaults delete` of the real
    settings.
  - **`quit-running`** (the real app) and **`scratch-pids`**, for the
    project's own `run` and screenshot targets.

`make run` stays the project's, and is for a person: the real build, in
front.

## iOS: every simulator build is a scratch build

On iOS the test is whether writes can reach real data. On a simulator they
cannot, so every simulator build is a scratch build: through build settings
conditioned on `[sdk=iphonesimulator*]` it gets the key, the name
"MyApp Scratch" and (scratch-look) the banded icon. A device build never
is. `apply.md` has the settings.

## What it asks of a project

- A Mac app built by `make`, by a script (`build.sh`) or `xcodebuild`.
- `ScratchBuild.swift` in a module every check can import, and the app's
  own scratch checks replaced by `ScratchBuild.isScratch` (the steps in
  `apply.md`).
- [`scratch-look`](https://github.com/tikitu/app-tooling/tree/main/patterns/scratch-look),
  for the icon (`make-scratch-app.sh` needs its script).
- `AGENTS.md` telling agents to use `make run-scratch`, never `make run`.

## An identity that lasts, and is never the real app's

macOS recognises an app by its signature's *designated requirement*. Signed
ad hoc and given none, an app gets the hash of that one build
(`cdhash H"…"`), so every build is another app: its Open Recent list is
empty after each one, without a message. So both apps, when they are signed
ad hoc, are given a requirement on their own bundle id:

```
MyApp.app          designated => identifier "com.example.MyApp"
MyApp Scratch.app  designated => identifier "com.example.MyApp.scratch"
```

The two must never be one app to macOS. `check-signing.sh` fails if the real
app has a scratch build's bundle id or `ScratchBuild = YES`, or the scratch
build lacks either, which it can tell from one app alone. It fails if either
has a cdhash requirement, if either's does not name its own bundle id, or if
either app meets the other's, whichever way round; embedded helper apps are
compared too, except inside frameworks. It asks `codesign` who meets a requirement rather than only
comparing the text, because what counts is the identifier in the signature:
a bundle signed as the real app passes for it whatever its own requirement
says.

**Any program can claim an identifier.** A requirement on nothing else is
met by whatever is signed with that id, by anyone, and so is any privacy
permission given to the app. That is acceptable for an app built and run on
one's own Mac, and not for one that is distributed. A certificate brings a
requirement that names its owner as well, so a build signed with one is
never given `-r`, and `check-signing.sh` refuses it if it was. Signing again
with a certificate (`make dist`) replaces the ad hoc requirement.

What macOS keeps for an app, on macOS 26:

| | With the requirement on the bundle id | Tried? |
|---|---|---|
| Open Recent | kept across builds. Lost once more when an app changes over, since the old list belongs to the old build | yes, sandboxed and not |
| The sandbox container | no difference: an ad hoc build's container goes by its bundle id and "no signer". The changeover opens the same container | yes |
| Items in the login keychain | **no help**: an item also records the cdhash of the ad hoc build that made it, so the next build is asked for the keychain's password, as before. An app that keeps secrets there wants a certificate | yes, on a throwaway keychain of the same kind |
| Privacy permissions (camera, folders, automation…) | should be kept: macOS records the requirement of the app that was allowed, and checks later builds against it ([TN3127](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements)). Expect to be asked once more at the changeover | no |

An ad hoc build does not meet the requirement of a build of the same id
signed with a certificate. Where both run on one Mac, the ad hoc one still
finds what the signed one left closed to it: an empty Open Recent, or a
container that will not open.

## A scratch build never launches anything that defaults to real data

A scratch build starts only scratch builds: its own embedded helpers
(which `make-scratch-app.sh`, or the scratch configuration, makes scratch
too), never the real helper by its path or bundle id. Code that names a
helper's bundle id derives it from the app's own
(`Bundle.main.bundleIdentifier`), so the scratch app names the scratch
helper. Each helper reads `ScratchBuild.isScratch` from its own Info.plist:
nothing travels in launch arguments, which a sandboxed app cannot pass on
anyway (`NSWorkspace.OpenConfiguration.arguments` is silently ignored when
the caller is sandboxed).

## What it does not do

- **No seed data.** The scratch database starts empty. A project that wants
  a copy of real data in it writes that target itself, copying from a
  backup, never the live file.
- **URL schemes and document types are copied as they are.** A scratch
  build registers the same ones as the real app, and Launch Services may
  pick either to open a link or a document.
- **It checks the signatures of apps only.** Other code inside the bundle (a
  command-line helper, a framework, an extension) keeps the requirement it
  was signed with. A command-line helper that is the same file in both
  builds is one program to macOS. Apps inside frameworks (an updater, say)
  are taken to be someone else's: the check lists them as not checked.
- **It cannot check what a project's own target does afterwards.** The check
  has to be the last line of `build-scratch`, and of the target that builds
  the real app. A target that changes or signs an app after it leaves a bad
  one behind and still succeeds; for the scratch build `make run-scratch`
  then refuses, and for the real one only `make install`
  ([`mac-install`](https://github.com/tikitu/app-tooling/tree/main/patterns/mac-install)),
  if its bundle id, signature or requirement is another app's.
- **It has no exception for a vendor's app that both builds embed** outside a
  framework: the check fails, because it is no scratch build and the two are
  one app to macOS. Only an
  Xcode app can meet this (`make-scratch-app.sh` gives each embedded app an id
  of its own). If yours does, the pattern needs a parameter for it: ask for
  one in app-tooling.
- **It is not the guarantee against syncing.** The scratch build has no
  iCloud entitlement and does not start sync, but for an app that syncs the
  guarantee is that agents' builds are not entitled to sync at all:
  [`sync-configuration`](https://github.com/tikitu/app-tooling/tree/main/patterns/sync-configuration).
