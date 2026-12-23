# Changelog

All notable changes to the standard are documented here.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
Release tags are `vX.Y.Z`; the fleet-facing major tag (`v2`) is a moving
pointer advanced by `major-tag.yml` after a release is cut, not a release of
its own.

## [Unreleased]

- Check both naming styles in checkmate and flag direct integer conversions
  that can silently truncate count arguments.

- Add `tools/review.R` for a local advisory review of naming, imports,
  unreachable code, unused helpers and duplicate function bodies.

- Enable checks for unreachable code and unused package attachments alongside
  the default check for unused local variables. Exempt the test runner from
  the attachment rule and document advisory package-wide checks. Copy the updated `.lintr`
  into each consuming package when upgrading the shared workflow.

## v2.5.0

Removes the link check's `exclude` input, which strictly calls for a major
version. It ships on `v2` because no caller passes it any more: tuber, tubern,
rdomains and virustotal, the four that did, moved their lists to `lychee.toml`
first.

- `reusable-link-check.yml` calls the shared lychee workflow in
  gojiplus/.github, which Python and other repos use too, and keeps only the
  R default `paths`. Its `exclude` input is gone: a repo's exclusions go in
  `lychee.toml`, which lychee reads by itself, so preen, the pre-commit hook
  and this workflow share one list. Accepted status codes now match preen's:
  400, 401, 403 and 405 join 429.

## v2.4.0

- `extra-packages` input on the coverage and lint workflows, empty by default
  and added to what each installs. Both install the package's dependencies,
  and a Suggests entry archived on CRAN (R2WinBUGS's BRugs) stops pak's
  resolution before covr or lintr runs, with no way around it from the repo.
  The check and pkgdown workflows already had the input; `BRugs=?ignore` there
  is what got R2WinBUGS's check and site past the same failure.
- The coverage workflow installs pandoc before resolving dependencies, as the
  check and pkgdown workflows do. Otherwise `setup-r-dependencies` probes for
  pandoc by resolving the dependencies itself, ignoring `extra-packages`, and
  fails on the same archived Suggests entry.

- `tinytex` and `tinytex-packages` inputs on the check workflow, off by
  default. A PDF vignette (`output: pdf_document`, or Sweave) cannot build on
  a runner without LaTeX, so `R CMD build` fails at "creating vignettes" and
  the package is never checked at all. mi, R2WinBUGS and R2OpenBUGS were the
  first adopters to hit it. `tinytex-packages` exists because Sweave's
  `texi2pdf`, unlike rmarkdown, does not install missing LaTeX packages on
  demand: the BUGS vignettes stop on `a4wide.sty`. Nothing changes for a repo
  that does not set them.

## v2.3.0

- Require US English. `reusable-lint.yml` runs codespell with the `clear`,
  `rare` and `en-GB_to_en-US` dictionaries and fails on a misspelling. CI here
  runs the same command on this repo and on fixtures: US English passes,
  British spelling fails, words in `.codespellrc` pass, and a `.codespellrc`
  that drops the British dictionary still fails.
  Migration: run `codespell --builtin clear,rare,en-GB_to_en-US` in the
  package, fix what it reports (regenerating `man/` after roxygen edits), and
  put words the package does not own in `.codespellrc`. A package with British
  spelling fails `lint.yml` once it consumes a release that includes this.
- `adopt.sh` registers an existing `.codespellrc` in `.Rbuildignore`.

## v2.2.0

- Pin the Ubuntu jobs of the check, coverage, lint, pkgdown and Sphinx
  workflows to `ubuntu-24.04`. On the image `ubuntu-latest` now resolves to,
  `sudo` ignores `-E`, so `r-lib/actions/setup-r-dependencies` (v2.14.0) loses
  `R_LIB_FOR_PAK` and fails installing pak with "zero-length 'path' argument".
  Return to `ubuntu-latest` once r-lib/actions handles that image.

- Add implementation-review guidance for argument validation, vector semantics,
  structured conditions, and behavioral tests, with official Posit/r-lib sources.
  This is advisory: no workflow, drift-check, or dependency migration is required.

- Require successful CI for the target default-branch commit before promoting
  a major tag, and default manual promotion to the current `v2` channel.
- Define authority, conformance scope, revision provenance, consumer-test
  limits, and coordinated changes to requirements and implementations.

- Parse workflow job references with `yaml` so comments and `@v20` cannot satisfy an `@v2` check; report malformed YAML explicitly.
- Test reference parsing with positive and adversarial fixtures. `drift.R` now requires `yaml`.
- Compare consumer lint configuration with the documented `v2` standard.

- Ships the v2.1.1 change below, which was never tagged, so `v2` had stayed
  at v2.1.0.

## v2.1.1

`reusable-sphinx.yml`'s deploy job no longer declares its own permissions. It
declared `pages: write` and `id-token: write`, and GitHub validates the scopes
a called workflow requests when it loads the file, before any `if:` is
evaluated. A caller passing `deploy: false` therefore had to grant
`pages: write` for a job it would never run, which is exactly backwards: the
tuber pilot passes `deploy: false` *because* it must not touch Pages, and its
first run ended in `startup_failure` rather than building anything. The job now
inherits whatever the caller granted.

## v2.1.0

Added `reusable-sphinx.yml`, a site build for packages documented with
[rd2sphinx](https://github.com/gojiplus/rd2sphinx) instead of pkgdown. It
renders the package's Rd topics into semantic Sphinx objects and builds them
with `sphinx-build -W --keep-going`, uploading the HTML as an artifact and
deploying to Pages only when the caller passes `deploy: true`.

A repository publishes one site, so at most one workflow may carry
`deploy: true`. A `sphinx-docs.yml` without it is a parallel build uploading an
artifact and sits happily beside `pkgdown.yml`; one with it replaces the
pkgdown shim. `adopt.sh` and `drift.R` both read the flag rather than the
filename.

Also fixed a disagreement between the two tools that predates this release:
`adopt.sh` deleted every workflow it found, including `rhub.yaml` and
`statistical-tests.yml`, which `drift.R` has always named as legitimate. A
repo could therefore be adopted into the drift the audit was written to
prevent. Both now work from the same list.

Nothing here changes what a currently-green repo must do, so this is a minor
release and `v2` moves to it.

## [2.0.1] - 2026-08-20

### Fixed

- `adopt.sh` keeps the inputs a repo has already set on a canonical shim.
  Rewriting the file used to discard them: tubern, rdomains and virustotal
  each lost their `link-check` `exclude:` list during the 2.0.0 rollout --
  the API endpoints that answer 404 to an unauthenticated GET -- and only a
  human reading the diff kept the job from going red on the next push.
  Carried inputs land beside the coverage shim's own `secrets:` block rather
  than replacing it, and `ci.yml` asserts both.

- `drift.R` no longer fails guess for `statistical-tests.yml`. STANDARD.md
  names it as the fleet's one legitimate bespoke workflow while
  `allowed_extra` listed only `rhub.yaml`, so the repo was permanently
  drifted with nothing to fix -- a rule stated in one place and contradicted
  in another, which is the failure this repo exists to prevent.

- `FLEET` tracks `gojiplus/superdf`. `soodoku/superdf` now redirects there, so
  the weekly fleet-drift clone was following a redirect. The duplicate-repo
  finding in the census is marked resolved.

## [2.0.0] - 2026-08-20

### Added

- The `ci.yml` fixture is now a git repository with a tag, so the
  version-vs-tag rules are exercised rather than skipped as "no tags, so
  pre-release". Three named cases: a version ahead of its tag drifts, a fresh
  submission record excuses it, and a years-old one does not.

### Changed

- **Breaking.** `reusable-pkgdown.yml` hands the built site to GitHub Pages as
  an artifact instead of force-pushing it to a `gh-pages` branch. Callers must
  replace `permissions: contents: write` with `contents: read`, `pages: write`
  and `id-token: write`, and the repo's Pages source must be set to GitHub
  Actions -- `gh api -X PUT repos/OWNER/REPO/pages -f build_type=workflow`,
  which `adopt.sh` now prints. A repo left on the old shim fails at startup
  with no log; one left on a branch Pages source deploys successfully and
  publishes nowhere.

  The fleet's own evidence for the change: tuber's Pages source was already set
  to Actions while CI kept pushing to `gh-pages`. Every pkgdown run reported
  success while the live site served a build of a commit no longer in
  `master`'s history, at 2.0.0, against `gh-pages` and a committed `docs/` that
  both said 2.0.0.9000. py-canon's `reusable-docs.yml` has published this way
  all along; this closes the gap between the two canons.

- **Breaking.** Generated `docs/` is no longer version-controlled. `adopt.sh`
  adds `/docs/` to `.gitignore` and untracks what is there; `drift.R` fails a
  repo that still commits it. The site is a build product with one publisher,
  which is the position [R Packages (2e)](https://r-pkgs.org/website.html)
  arrives at as well.

- Deploys run from the default branch only, not from tags. The `github-pages`
  environment's deployment branch policy names the default branch, so a
  tag-triggered deploy would block rather than publish -- and the release
  commit's own push has already deployed it.

- The fleet pin moves to `@v2` across all five shims.

### Fixed

- `drift.R` no longer treats an old `CRAN-SUBMISSION` as a submission still in
  flight. CRAN answers within weeks, so a record past 60 days is a submission
  that never landed and was never cleaned up. bloomjoin's sat for eleven
  months over an attempt that never reached CRAN, and for that whole time it
  excused a real version-vs-tag drift -- the exact failure the in-flight
  carve-out was supposed to be narrow enough to avoid.

## [1.3.2] - 2026-08-20

### Fixed

- `adopt.sh` registers `^\.lintr$` in the repo's `.Rbuildignore`. It writes
  that file, so leaving it unregistered earned a NOTE from `R CMD check`
  about a hidden file shipped in error. bloomjoin was the first adopter whose
  `.Rbuildignore` did not already happen to cover it; the other three did, so
  the gap went unseen through three adoptions.
- `drift.R`'s table no longer runs one field into the next. It prints with
  `sep = ""`, so a value at or over its column width lost its separator, and
  a `.9000` dev version -- which the standard itself prescribes between a
  release and the next submission -- is one character too wide. tuber's row
  read `2.0.0.9000v2.0.0`.

## [1.3.1] - 2026-08-19

### Fixed

- Every reusable workflow now sets `timeout-minutes`. Only the lint workflow
  had one, so a job that stalled inside `r-lib/actions` ran until GitHub's
  six-hour default: during the virustotal 0.7.0 release three of them sat in
  `setup-r` for two hours apiece. The bounds are generous (60 minutes per
  check leg, 45 for coverage and pkgdown, 15 for the link check) because they
  exist to catch a hang, not to police a slow package.
- `drift.R` no longer reports a release in flight as drift. The release
  process tags after CRAN accepts, so between `submit_cran()` and the
  acceptance email a package legitimately sits at the new version with the
  previous tag; `CRAN-SUBMISSION` naming that same version is the evidence,
  and it is written by `submit_cran()` rather than by hand. A submission
  record for an *older* version is still a stale-file note.

## [1.3.0] - 2026-08-19

### Added

- A `not-cran` input on the check and coverage workflows, off by default.
  `skip_on_cran()` runs a test only when `NOT_CRAN` is `"true"`, and nothing
  in the fleet's CI sets it — not `r-lib/actions/check-r-package`, not
  `rcmdcheck`, not `covr`, each verified rather than assumed. That is 72
  `skip_on_cran()` call sites across six packages whose tests run nowhere at
  all. Off by default because turning it on can redden a repo whose skipped
  tests were quietly failing; that is worth finding out one repo at a time.

### Fixed

- The canonical `.lintr` admits `SNAKE_CASE`, for package constants. `guess`
  keeps 33 of them in one file and could not fix it locally, since the lint
  workflow enforces the config byte-identical. Second fix the rollout has
  sent back to the standard.

## [1.2.1] - 2026-08-19

### Fixed

- The canonical `.lintr` excludes `tests/testthat/_fixtures`. `httptest2`
  records non-200 API replies as `.R` files, and linting generated code
  produced 15 unfixable lints in the virustotal pilot — the first thing the
  pilot sent back to the standard.

## [1.2.0] - 2026-08-19

### Added

- A lint standard. One canonical `.lintr` — tidyverse defaults, 100-character
  lines, `dotted.case` admitted beside `snake_case`, both deviations measured
  from the fleet — materialized into each repo by `adopt.sh` and enforced by a
  fifth reusable workflow, `reusable-lint.yml`, which first diffs the repo's
  copy against canon and then runs `lintr::lint_package()`. Style tests in the
  test suite (`test-pkg-style.R` / `expect_lint_free()`) are now drift:
  `adopt.sh` deletes them and `drift.R` fails a repo that has one.
- A "Releasing to CRAN" section in STANDARD.md. The checklist itself is
  `usethis::use_release_issue()` — usethis wins on any disagreement — and the
  section records only the fleet's additions: the link-check/urlchecker split,
  R-hub v2 via `rhub.yaml`, the revdep step, why the spelling test is allowed
  in the suite while the lint test is banned, submission-file hygiene, and the
  post-release dev-version bump the drift audit's `.9xxx` carve-out encodes.
- `FLEET` (seven `org/repo` lines; an entry means monitored, not conforming)
  and `docs/fleet-inventory.md`, a census taken before rolling the lint
  standard out: CRAN status maintainer-verified per package, per-repo drift
  from an actual `drift.R` run, and the out-of-scope list with reasons
  (aws.alexa dead, dann hands-off and CRAN-name-blocked, distortions a
  research repo). A weekly non-gating `fleet-drift` job in `ci.yml` clones
  `FLEET` and writes the audit table to the step summary.
- `drift.R` now audits everything STANDARD.md claims: the `.lintr` copy,
  LICENSE and NEWS.md presence, lint kept out of the test suite, and the
  DESCRIPTION-version-versus-tag rule (with a `.9xxx` dev-version carve-out)
  as a failure rather than a note. `rhub.yaml` becomes a sanctioned extra
  workflow; stale `CRAN-SUBMISSION`/`CRAN-RELEASE` files are noted.

- A `LICENSE` file. The standard has always required one of every package it
  governs; the repo that states the requirement now meets it.
- This changelog. Changing the fleet's mind was already a pull request to
  STANDARD.md; now each released change of mind is recorded in one place.
- r-canon validates its own changes: `ci.yml` runs actionlint and shellcheck,
  exercises `adopt.sh` and `drift.R` against a fixture package, and self-calls
  `reusable-link-check.yml`, all behind a single `gate` context (#2, #4, #5).
- Dependabot action bumps land without a human, by reference to py-canon's
  reusable auto-merge workflow (#3, #6).

## [1.1.0] - 2026-08-10

### Added

- `reusable-link-check.yml` and its `link-check.yml` shim: lychee over README,
  NEWS, DESCRIPTION, vignettes and `R/`, weekly as well as on push, because
  R's own URL database never sees image sources like README badges (#1).

### Changed

- Every `uses:` in the reusable workflows is pinned to a commit SHA with the
  version in a trailing comment, watched by Dependabot (#1).

History before 1.1.0 — the first four workflows, `adopt.sh`, `drift.R` and the
testthat-edition audit — predates this changelog and semver tags; see the git
log.
