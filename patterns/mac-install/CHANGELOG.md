# mac-install changelog

## Unreleased

**`make install` refuses an app that is not the one the project names**: a
scratch build (`ScratchBuild = YES`, or a bundle id ending `.scratch`), or an
app whose `Info.plist` or signature has another id than
`MAC_INSTALL_BUNDLE_ID`. Installed, it would be another app to macOS, on
other data. The files arrive with the update. To check, without installing:
build the target `MAC_INSTALL_BUILD` names, and compare `plutil -extract
CFBundleIdentifier raw "<MAC_INSTALL_APP>/Contents/Info.plist"` with
`MAC_INSTALL_BUNDLE_ID` in the `Makefile`. If they differ, the app's is
right, unless it is a scratch build's: correct the variable.

## v0.7.0 (2026-11-02)

First version, from an app whose installed build had always been `1` and
whose Dock kept an old icon after a new one was installed. `make install`
builds with a date-and-time build number, quits a running copy by path,
replaces it with `ditto`, registers it, and restarts it if it was running;
it warns when the build number has not risen. `make
mac-stale-registrations` lists (and with `UNREGISTER=1` unregisters) other
LaunchServices registrations of the bundle id. The README has the order in
which to clear icon caches, ending with the one that needs sudo. Tried on
the starter, installing into a scratch directory. To adopt: follow
`apply.md`, which replaces a project's own `install` target.
