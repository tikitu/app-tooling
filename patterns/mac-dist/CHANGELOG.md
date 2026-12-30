# mac-dist changelog

## v0.13.0 (2026-12-09)

- **A release asks for the signing key once, not once per signed file.**
  `make signing-keychain-setup P12=<the Developer ID's .p12>` puts the
  Developer ID in a keychain of its own,
  `~/Library/Keychains/developer-id.keychain-db`, first on the search list,
  where `codesign` may use it without asking. Where that keychain exists,
  signing checks that it is on the search list and that no other keychain
  holds the Developer ID, locks it (so the first signature asks for its
  password, in a dialog), signs with `--keychain`, and locks it again after
  the app's signature. Without it, nothing changes. README, "The signing
  keychain". To catch up:
  - A project with `MAC_DIST_SIGN_NESTED`: make that target depend on
    `lock-keychain`, and end each signing line with `|| {
    $(mac_dist_lock); exit 1; }` (apply.md, step 3). Without the
    dependency, the nested code may be signed before the keychain is
    locked, and the app's signature then asks for the password a second
    time.
  - A project that signs anything else for a release after `sign` (a
    command-line tool released beside the app): sign it in
    `MAC_DIST_SIGN_NESTED` instead, or it asks for the password again.
  - Each Mac that releases, if it wants one password per release: `make
    signing-keychain-setup` once, in a terminal, then delete the Developer
    ID from the login keychain.

## v0.12.0 (2026-12-09)

- **`make dist` refuses a checkout with changed or untracked files.** It
  only required the tag at `HEAD`, so a modified file, or one never added,
  went into a signed and notarized release named after a commit that does
  not contain it. `check-version` now fails when `git status --porcelain`
  lists anything, and shows what. Git-ignored files do not count, and the
  check runs before the clean, so only what was there beforehand matters.
  `verify-release` (the trial without a tag) does not check. To catch up:
  commit the update first, with any other catch-up, so that the tree is
  clean. Then build the release once (`make <MAC_DIST_BUILD>`) and run `git
  status --porcelain`. Anything it lists is build output the `.gitignore` is
  missing, which `make dist` will now refuse: add it to `.gitignore`, and
  commit that.

## v0.11.0 (2026-11-27)

First version: the starter's `make dist` and `make github-release`, moved
into `mk/mac-dist.mk`, from three apps that had each copied the starter's
`Makefile` and then changed their copies apart. Two of their changes are in
the pattern: `notary-setup` takes an App Store Connect team API key
(`API_KEY`, `API_KEY_ID`, `API_ISSUER`) as well as an Apple Account, and
nested code (a helper tool, a helper app) is signed first by a target the
project names as `MAC_DIST_SIGN_NESTED`, with `$(mac_dist_codesign)`. To
adopt: follow `apply.md`, which replaces a project's own release targets.
