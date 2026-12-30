# mac-install changelog

## v0.14.0 (2026-12-30)

*Before these steps, read "Updating" in
`docs/app-tooling/pattern-imports/README.md`, which this update may have
changed.*

**`make install` refuses an app that is not the one the project names**: a
scratch build (`ScratchBuild = YES`, or a bundle id ending `.scratch`), or an
app whose `Info.plist`, signature or designated requirement is for another id
than `MAC_INSTALL_BUNDLE_ID`. Installed, it would be another app to macOS, on
other data. The files arrive with the update.

To check, without installing (and not with `apply.md`'s Verify, which
launches a copy of the real app): build the target `MAC_INSTALL_BUILD` names,
and compare `plutil -extract CFBundleIdentifier raw
"<MAC_INSTALL_APP>/Contents/Info.plist"` with `MAC_INSTALL_BUNDLE_ID` in the
`Makefile`. If it cannot be built here (no certificate or profile on this
Mac), take the id from the build script or Xcode project instead, and record
that the built app was not checked. If they are the same, there is nothing to do. If not, change only
what is plainly wrong:

- the app is a scratch build, or another variant than the released one:
  point `MAC_INSTALL_BUILD` and `MAC_INSTALL_APP` at the released one;
- the app's id is the one the project releases under (its build script or
  Xcode project, and `Contents/Info.plist` of the installed copy, agree):
  correct `MAC_INSTALL_BUNDLE_ID`;
- anything else: change nothing, and report the ids. `make install` refuses
  until it is settled, and the installed app stays as it is.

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
