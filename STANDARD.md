# The standard

One versioned standard for the R packages. Changing the fleet's mind is a pull
request to this file and the workflows beside it.

This is deliberately smaller than [py-canon](https://github.com/gojiplus/py-canon).
R already has good, better-maintained answers for most of what py-canon carries:
`usethis` and `rcompendium` scaffold packages, `r-lib/actions` runs the CI steps,
`pkgdown` builds the site, `lintr` and `styler` handle style, `R CMD check --as-cran`
is the conformance bar. What R has no answer for is keeping a *set* of repos on
one standard, because `r-lib/actions` ships example workflows to **copy** rather
than workflows to **reference**. Copies drift. That gap, and only that gap, is
what lives here. The implementation guidance below records fleet review defaults
while relying on upstream R tooling and documentation.

## Authority and conformance

STANDARD.md defines the R fleet requirements. Reusable workflows, the canonical
`.lintr`, adoption scripts, and drift checks implement those requirements. A
conflict between prose and behavior is a defect to resolve, not an implicit
exception. R CMD check, testthat, lintr, and the documentation tools remain the
underlying checks; r-canon coordinates their use across repositories.

`FLEET` records monitored repositories. `tools/drift.R` checks selected
configuration and adoption rules; it does not execute package tests or certify
scientific correctness. Report its findings alongside the consumer's actual
check, lint, coverage, and documentation runs. Record consumer and r-canon
commits, tool versions, skipped or unavailable checks, and any reviewed
exceptions. A partial or empty assessment cannot establish full conformance.

Changes to requirements include affected workflow/script changes, positive and
negative fixtures, and migration notes in CHANGELOG.md. The local `tools` CI
job tests adoption and rejection of drift; the reusable package-check and site
build workflows additionally need representative consumer runs. State that
coverage rather than claiming local fixtures execute every consumer job.

Release tags are immutable snapshots; a major tag such as `v2` is an update
channel. Record its resolved commit for assessments. Promotion requires the
target commit to be on the default branch and to have a successful CI run there.
Breaking requirement changes use a new major channel with migration guidance.

## What every package does

| | |
|---|---|
| CI | References the five reusable workflows below, pinned to `@v2` |
| Workflow filenames | `R-CMD-check.yml`, `test-coverage.yml`, `link-check.yml`, `lint.yml`, and one site workflow: `pkgdown.yml` or `sphinx-docs.yml` — exactly these |
| Checks on | Ubuntu release/devel/oldrel-1, macOS release, Windows release |
| Check bar | `R CMD check --as-cran` clean; warnings fail the build |
| Tests | `testthat`, edition 3, under `tests/testthat/` |
| Lint | The canonical `.lintr` from this repo, byte-identical, enforced in CI by `lint.yml` — never in the test suite |
| Spelling | US English: codespell with `clear,rare,en-GB_to_en-US`, enforced in CI by `lint.yml` |
| Docs | roxygen2, and a site built in CI and published to GitHub Pages — `pkgdown` by default, or Sphinx via `rd2sphinx`; generated output is gitignored, never committed |
| Version | Semantic, in `DESCRIPTION`, matching a `v`-prefixed git tag; `.9xxx` dev versions between releases |
| License | Declared in `DESCRIPTION` with a `LICENSE` file |
| News | `NEWS.md`, newest first, one section per released version, a `(development version)` header on top between releases |

## Implementation guidance

These are review defaults for new or substantially revised R code, not additional
automated conformance gates. `tools/drift.R` does not inspect implementation
quality or require these dependencies. Existing packages can adopt the guidance
as their APIs change; this addition requires no workflow or dependency migration.

Use established libraries for general argument validation, vector semantics, and
conditions. Keep scientific constraints explicit in the package: a generic type
check cannot establish valid weights, identifiers, sampling designs, or inference.
Prefer the smallest coherent dependency set that removes substantial duplicated
machinery; importing the tidyverse metapackage is not a prerequisite.

| Need | Default to consider |
|---|---|
| User-facing errors and warnings | `cli::cli_abort()` / `cli::cli_warn()` for contextual messages; `rlang::abort()` / `rlang::warn()` for structured conditions |
| Scalar arguments and allowed choices | Prefer `checkmate` assertions; `rlang::arg_match()` for exact choices and `rlang::check_dots_empty()` for unused `...` |
| Vector type, size, coercion, and recycling | `vctrs` where its semantics fit the API; explicitly define accepted types, missingness, size, and lossy-cast behavior |
| Package workflow | `usethis`, `devtools`, `roxygen2`, `testthat` edition 3, and `pkgdown` |

Consult the current official references before choosing APIs. For example,
[`vec_assert()` and `vec_is()` are questioning](https://vctrs.r-lib.org/reference/vec_assert.html);
the maintainers recommend `obj_check_vector()` / `obj_is_vector()` for vector
checks, `vec_check_size()` for size, and type predicates or `vec_cast()` as
appropriate. Casting is a deliberate API decision, not a substitute for rejecting
invalid inputs. Small base-R checks remain appropriate when they express the
contract clearly; avoid inventing another general-purpose assertion framework.

Document argument types, sizes, special values and return shapes in roxygen.
Validate each public input once before side effects. Share checks across
entry points with the same contract. Check missingness, bounds and finiteness
as needed. Use `assert_count(limit, positive = TRUE, tol = 0)` for a positive
page size and `assert_int(index, lower = 1, tol = 0)` for a one-based index.
The [default tolerance](https://mllg.github.io/checkmate/reference/checkCount.html)
accepts near integers. For exact counts, test that `2` and `2L` pass and
`2 + 1e-9` and `2 - 1e-9` fail before any request or write. Use an explicit
tolerance when measured or computed values warrant one.

Give errors stable package-specific classes when callers need to distinguish
failures. Put machine-readable issue codes, fields, and evidence in condition
metadata; consumers should not parse prose. Preserve the originating condition
with `parent` when translating an error and report the caller rather than a
private validation helper. See the official
[`rlang` condition reference](https://rlang.r-lib.org/reference/abort.html) and
[`cli` error reference](https://cli.r-lib.org/reference/cli_abort.html).

Test accepted and rejected inputs, boundary cases, and observable behavior. For
conditions, assert the class and metadata that callers depend on; use snapshots
when reviewing the rendered diagnostic is valuable. A snapshot of an error
message alone does not verify a machine-readable contract. When replacing manual
validation, check the intended behavior for `NULL`, missing values, empty vectors,
wrong sizes, classes, coercion, and recycling rather than merely shortening code.

Use upstream guidance rather than maintaining a second R development handbook:

- [R Packages, by Hadley Wickham and Jenny Bryan](https://r-pkgs.org/).
- [Posit's R package development skills](https://github.com/posit-dev/skills/tree/main/r-lib),
  especially `r-package-development`, `r-cli`, `r-testthat`, and
  `r-tidyverse-style`. The package-development skill credits Simon P. Couch.
- Official references for [argument matching](https://rlang.r-lib.org/reference/arg_match.html),
  [unused dots](https://rlang.r-lib.org/reference/check_dots_empty.html), and
  [checkmate](https://mllg.github.io/checkmate/).

Read the relevant upstream skill when available; it is guidance, not an implicit
change to this fleet's standard. In particular, retain the formatter selected
below until a separate tooling migration is agreed. Use R syntax supported by
the package's declared minimum R version. Modernization should improve the API
and its implementation without introducing unrelated formatting or dependency
changes.

## Consuming it

Five workflow files, a few lines each, plus one copied `.lintr`. Everything
else lives here.

`.github/workflows/R-CMD-check.yml`:

```yaml
name: R-CMD-check
on:
  push:
    branches: [main, master]
  pull_request:
    branches: [main, master]
jobs:
  check:
    uses: gojiplus/r-canon/.github/workflows/reusable-check.yml@v2
```

`.github/workflows/pkgdown.yml`:

```yaml
name: pkgdown
on:
  push:
    branches: [main, master]
  pull_request:
    branches: [main, master]
  release:
    types: [published]
  workflow_dispatch:
jobs:
  pkgdown:
    permissions:
      contents: read
      pages: write
      id-token: write
    uses: gojiplus/r-canon/.github/workflows/reusable-pkgdown.yml@v2
```

That `permissions` block is required, not decorative. A called workflow cannot
grant itself more than the caller has, so anything the site job needs has to be
granted here first. Omit it and the run fails at startup in zero seconds with
no log to read.

`contents: read` looks redundant — it is the default — but naming any scope in
a `permissions` block sets every unnamed one to `none`, so leaving it out takes
read access away from the checkout. `pages: write` and `id-token: write` are
what the deploy needs: it hands Pages an artifact under an OIDC token rather
than pushing a branch.

`.github/workflows/test-coverage.yml`:

```yaml
name: test-coverage
on:
  push:
    branches: [main, master]
  pull_request:
    branches: [main, master]
jobs:
  coverage:
    uses: gojiplus/r-canon/.github/workflows/reusable-coverage.yml@v2
    secrets:
      CODECOV_TOKEN: ${{ secrets.CODECOV_TOKEN }}
```

The `secrets:` block is optional. Without a token, coverage is still computed,
printed and kept as a build artifact; only the Codecov upload is skipped.

`.github/workflows/lint.yml`:

```yaml
name: lint
on:
  push:
    branches: [main, master]
  pull_request:
    branches: [main, master]
permissions:
  contents: read
jobs:
  lint:
    uses: gojiplus/r-canon/.github/workflows/reusable-lint.yml@v2
```

`.github/workflows/link-check.yml`:

```yaml
name: link-check
on:
  push:
    branches: [main, master]
  pull_request:
    branches: [main, master]
  schedule:
    - cron: "0 6 * * 1"
  workflow_dispatch:
permissions:
  contents: read
jobs:
  links:
    uses: gojiplus/r-canon/.github/workflows/reusable-link-check.yml@v2
```

The `permissions` block here does the opposite job to the one on `pkgdown`.
That one *grants* write so a deploy can happen; this one *caps* the token at
read. A called workflow can only narrow what its caller holds, so the caller is
where the ceiling is set, and a repo whose default token is read-write would
otherwise hand one to a job that only ever reads files.

The `schedule` is not decorative either. External links rot without anyone
committing, so a package that is finished — which is most of them — would never
find out.

This does not duplicate `urlchecker` or the URL step in `R CMD check --as-cran`.
Both read R's own URL database, which collects link *targets* and never image
sources, so a README badge is invisible to them. tubern's R-CMD-check badge
pointed at a renamed workflow and returned 404 for months while `urlchecker`
reported "All URLs are correct!" against the same tree. Keep using `urlchecker`
for `\url{}` in `Rd` and for its redirect fixes; it answers a different question.

A URL that is alive but fails a bare GET -- an API base URL appearing in source
as a string constant answers 404 to an unauthenticated request by design -- goes
under `exclude` in `lychee.toml` at the repo root. lychee reads that file by
itself, so the same list serves this workflow, preen and the pre-commit hook:

```toml
exclude = ['^https://api\.example\.org/v1$']
```

Add `^lychee\.toml$` to `.Rbuildignore` with it, or `R CMD check` notes a
non-standard file at the top level.

## The site

`pkgdown` builds it, GitHub Actions publishes it, and the generated HTML never
enters git. `docs/` is in `.gitignore`; a local `pkgdown::build_site()` writes
a copy for looking at, and nothing else reads it.

This is the recommendation in [R Packages (2e), ch. 19](https://r-pkgs.org/website.html),
and one step past it. That book — and `usethis::use_pkgdown_github_pages()` —
keeps the definitive site on an orphan `gh-pages` branch that CI force-pushes.
Here the build is handed straight to Pages as an artifact, so there is no
parallel branch of generated files at all. The same mechanism the Python fleet
already uses, and one less thing in `git log`.

Publishing to a branch is what a repo's Pages setting has to agree with, and
that disagreement is the failure this was changed for. tuber's Pages source was
already set to Actions while CI went on pushing to `gh-pages`. Nothing read the
branch. Every pkgdown run reported success, and the live site went on serving a
build of a commit that is no longer in `master`'s history at all — at version
2.0.0, while `gh-pages` and the committed `docs/` both held 2.0.0.9000. Three
copies of the site, no two alike, and green checks over all of it.

So adoption includes one repo setting, and `adopt.sh` prints the command:

```bash
gh api -X PUT repos/OWNER/REPO/pages -f build_type=workflow
```

Deploys happen from the default branch only. The `github-pages` environment
carries a deployment branch policy naming that branch, so a tag-triggered
deploy would sit blocked rather than publish — and nothing is lost, since a
release is cut from a commit on the default branch and that push already
deployed it.

## The other site: Sphinx via rd2sphinx

`pkgdown` is the default and most packages should stay on it. A package may
instead publish a Sphinx site built by
[rd2sphinx](https://github.com/gojiplus/rd2sphinx), which reads `man/*.Rd`
through R's own Rd parser and writes semantic Sphinx objects. The shim is
`sphinx-docs.yml`, calling `reusable-sphinx.yml`:

```yaml
name: sphinx-docs

on:
  push:
    branches: [main, master]
  pull_request:
    branches: [main, master]
  workflow_dispatch:

jobs:
  sphinx:
    permissions:
      contents: read
      pages: write
      id-token: write
    uses: gojiplus/r-canon/.github/workflows/reusable-sphinx.yml@v2
    with:
      deploy: true
```

A repository publishes one site, so at most one workflow may carry
`deploy: true`. Which files exist is not the constraint. Leaving `deploy` off
builds the HTML and uploads it as an artifact without touching Pages, so a
package can run the Sphinx build beside its live pkgdown site and compare the
two before handing the deployment over. That is what the tuber pilot does, and
it is not drift.

What is drift is `pkgdown.yml` beside a *deploying* `sphinx-docs.yml`: two
workflows racing for one Pages deployment, which is how a site ends up serving
a build nobody can account for. `adopt.sh` skips the pkgdown shim when the
sphinx one deploys, and `drift.R` fails a repo carrying both.

The permissions block follows from `deploy`, and getting it wrong stops the
run before it starts. A caller passing `deploy: true` must grant `pages: write`
and `id-token: write` alongside `contents: read`, because a called workflow can
only narrow what the caller holds. A caller that does not deploy grants
`contents: read` and nothing else, and must not be made to hand out
`pages: write` for a job it never runs. The reusable workflow's deploy job
therefore declares no permissions of its own and inherits the caller's:
GitHub validates the scopes a called workflow requests when it *loads* the
file, before any `if:` is evaluated, so a static `pages: write` on that job
would fail every non-deploying caller at startup.

The build runs `sphinx-build -W --keep-going`, so a dangling cross-reference
fails review rather than shipping as a broken page. That bar is stricter than
pkgdown's, which is the point: Rd links become real Sphinx references, and a
reference that resolves to nothing is a defect the tool can see.

Why this is in the standard at all, given the rule below that a second way to
do something is drift: the fleet has a package whose documentation *is* the
Sphinx toolchain, and rd2sphinx is documented with rd2sphinx. A standard that
forbade its own tooling from using itself would be enforcing consistency
against the thing consistency is for.

## Lint and style

The canonical `.lintr` at the root of this repository starts with lintr's
defaults. Keep the default `object_usage_linter()` to flag local variables
that may go unused. Enable two additional checks alongside the existing
line length and naming rules.

- **`unreachable_code_linter()`** flags code after an unconditional
  `return()` or `stop()` and blocks such as `if (FALSE)`.
- **`unused_import_linter()`** flags packages attached with `library()` or
  `require()` that appear unused in that file. Check for side effects such
  as method registration before removing an attachment.
- **`line_length_linter(100L)`.** Three fleet configs had already chosen 100,
  and two more disabled the linter entirely rather than live with 80. 100 is
  the strictest bound the fleet has ever voluntarily held.
- **`object_name_linter` admits `dotted.case` and `SNAKE_CASE` beside
  `snake_case`.** Exported names in the older packages cannot be snake_cased
  without breaking their users' code, and one repo had already encoded exactly
  this compromise; the alternative was what three repos actually did, which
  was to disable the linter outright. `SNAKE_CASE` covers package constants —
  `guess` keeps 33 of them in one file, and there is no version of "rename
  `VALID_RESPONSE_VALUES`" that improves that code.

The test runner `tests/testthat.R` attaches the package for tests in other
files. Only the unused attachment check skips this runner. Keep it on for
individual tests. In lintr 3.4.0 a default `stop()` in `switch()` can
trigger a [false positive](https://github.com/r-lib/lintr/pull/3085).
Recheck with the upstream fix before suppressing a warning.

For a package-wide review, run `Rscript --vanilla tools/review.R /path/to/package`
from r-canon with lintr 3.4.0 or later, goodpractice 1.2.0 or later, desc, xml2 and pkgload.
Keep these review tools outside the package dependencies. Review trusted
code only. The tool uses `pkgload::load_all()` to resolve imports and helpers
against the current checkout. This executes top-level code and load hooks.
It skips compilation and attachment. If loading fails, the tool reports the
limitation and retains only the unused-local diagnostics from
`object_usage_linter()`. The command uses
lintr to check unused local variables, unreachable code and unused attachments.
It asks goodpractice for `complexity_unused_internal` and
`duplicate_function_bodies`. The duplicate check compares different files.

The advisory `count_tolerance_linter` flags omitted tolerances in
`checkmate` calls to `assert_count()`, `assert_int()` and their `check_*`
and `test_*` variants. It also covers `integerish` checks with literal
`len = 1` or `1L`. Prefer `assert_int()` for a scalar that cannot be missing.
It recognizes explicit qualification and named
imports, skips ambiguous positional calls and forwarded dots, and leaves
explicit tolerances for human review. The rule recognizes both spellings,
including `assertCount()` and `assert_count()`. Use snake case in new code.

The advisory `count_coercion_linter` flags a direct first use such as
`as.integer(k)` for common count and index arguments. For example, converting
`3 - 1e-9` gives 2. Use `assert_count(k, positive = TRUE, tol = 0, coerce = TRUE)`
when the algorithm needs a positive integer. Check wrappers, branches and
earlier uses separately. The linter cannot prove that validation ran.

The advisory review also checks production code under `R/` for snake case,
abbreviations such as `res`, `req` and `nms`, and suffixes such as `_final`
and `_v2`. Prefer names that describe meaning. Keep names required by an
external interface, including S3 methods and callbacks. Tests and vignettes
often illustrate external APIs, so they only get the dead code checks.

When `NAMESPACE` imports a specific function with `importFrom`, use the bare
name unless shadowing would change its meaning. For required checkmate
assertions, declare `@importFrom checkmate assert_string` (or the assertion
you use), regenerate `NAMESPACE`, then call `assert_string()`. Keep optional
dependencies qualified. The advisory check skips Suggests and Enhances.

An `NA` result means the check did not finish. Check reported names against
`NAMESPACE`, operator calls, callbacks, test helpers and build exclusions.
A pair of helpers can reference each other without either being reachable
from a public function. Check for repeated definitions under the same name
separately. A later assignment can silently replace an earlier function.

Two paths are excluded because nobody writes them by hand: `R/RcppExports.R`
(Rcpp generates it) and `tests/testthat/_fixtures` (where `httptest2` records
API responses — it writes non-200 replies as `.R` files, and the virustotal
pilot found 15 lints inside one of them, none of which a human could fix).

Everything else stays at the defaults — including the trailing-whitespace,
indentation and return linters that four repos had switched off. Those are a
one-time `styler::style_pkg()` cost, not an ongoing one, and `styler` with
tidyverse defaults is the prescribed fixer for exactly that reason. It is not
CI-enforced this round: lintr gates the load-bearing issues, and a formatter
check is a second, sometimes-disagreeing authority.

Unlike the workflows, the config is **materialized**: lintr reads its own file
and nothing can make it read a remote one, so every repo carries a copy and a
copy drifts. Two controls compensate. `reusable-lint.yml` diffs the repo's
`.lintr` against this repo's on every run, so a locally softened config goes
red the next push; and `drift.R` audits the same thing across checkouts. This
is the one place the "a copied file would just be drift" rule below bends —
with the diff as the guard, the copy cannot drift silently.

Lint runs in CI and **never in the test suite**. A
`tests/testthat/test-pkg-style.R` calling `lintr::expect_lint_free()` — four
fleet repos had one — is drift: lintr itself skips `expect_lint_free()` on
CRAN, so the test is dead weight exactly where tests matter, and everywhere
else it makes other machines' lintr versions into style oracles for
`R CMD check`. `adopt.sh` deletes the file; `drift.R` fails a repo that has
one. lintr does not need to sit in `Suggests` for CI to run it.

### US English

Every package is written in US English: file contents throughout the repo,
identifiers included. `reusable-lint.yml` runs codespell with the `clear`,
`rare` and `en-GB_to_en-US` dictionaries, and a misspelling fails the lint
job. The dictionaries are named in the workflow, so a repo cannot drop one.

A repo's `.codespellrc` holds only its exceptions: `skip` for data and
generated files, and `ignore-words-list` for words it does not own, such as a
value an upstream API spells the British way or a quoted title. A single line can carry
`# codespell:ignore` instead. `.codespellrc` is registered in `.Rbuildignore`;
`adopt.sh` adds the entry when the file exists.

Generated `man/*.Rd` files are checked, because they ship; fix the roxygen
comment and regenerate. `DESCRIPTION` sets `Language: en-US`.

## Inputs, and why there are so few

The check matrix is **not** an input. It is the five configurations CRAN runs,
and a package needing a different set needs a conversation rather than a knob —
a standard you can configure your way out of is not a standard. Drift re-enters
through options. The lint workflow's rules have no inputs, for the same reason;
its one input only adds dependencies to install.

The inputs that do exist cover the places packages legitimately differ:

| workflow | input | when to set it |
|---|---|---|
| check | `build-args` | A package with no vignettes can drop `--compact-vignettes` and its ghostscript dependency |
| check | `error-on` | Temporarily loosening to `"error"` while a warning is fixed. Say in a comment when it goes back |
| check | `extra-packages` | A package whose checks need something beyond `rcmdcheck` |
| check | `not-cran` | Run the `skip_on_cran()` tests. Off by default; see below |
| check | `tinytex` | The package has a PDF vignette (`pdf_document` or Sweave). Without LaTeX, `R CMD build` fails at "creating vignettes" and nothing gets checked |
| check | `tinytex-packages` | With `tinytex`, LaTeX packages a Sweave vignette loads that TinyTeX lacks; rmarkdown vignettes install their own |
| coverage | `extra-packages` | Added to `covr` and `xml2`. For a Suggests entry that cannot be installed, such as an archived package (`BRugs=?ignore`) |
| coverage | `not-cran` | The same, so coverage does not under-report what those tests cover |
| pkgdown | `extra-packages` | Same, for the site build |
| lint | `extra-packages` | Added to `lintr` and the package. Same use as coverage's: lintr needs the package installed |
| link-check | `paths` | A package whose prose lives somewhere other than the default set. One glob per line — a bare directory name matches nothing and still exits 0 |

## Action pinning

Every `uses:` in these workflows names a commit SHA, with the human-readable
version beside it in a comment:

```yaml
- uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
```

A tag like `@v7` is a label its owner can repoint at any time, including an
owner whose account has been taken over. Because the fleet runs these workflows
rather than copying them, code swapped in behind such a tag would execute in
every R repo at once, against their secrets, with no commit landing in any of
them. A SHA names one immutable tree, so nothing changes underneath us.

This is only safe because Dependabot is configured here for `github-actions`
and rewrites both the SHA and its comment when a real release ships. Pinning
without that automation is worse than floating tags: the pins never move and
the fleet quietly runs unpatched actions forever.

## Versioning

Tags version the workflows together. Repos reference the moving major tag `v2`,
so a fix here reaches every repo on its next run. Breaking changes to the
standard — anything that would make a currently-green repo fail — bump to `v2`,
and repos move over deliberately. Each release is recorded in
[CHANGELOG.md](CHANGELOG.md).

## Drift

`tools/drift.R` audits a set of checkouts against this file and exits non-zero
if any has drifted:

```bash
Rscript tools/drift.R ~/Documents/GitHub
```

A release in flight is not drift. The process below tags after CRAN accepts,
so between `devtools::submit_cran()` and the acceptance email a package sits
at the new version with the previous tag. `drift.R` treats that as a note
when `CRAN-SUBMISSION` names the same version, and as drift otherwise —
`submit_cran()` writes that file itself, so the evidence is not hand-made.

It reports whether each repo references `@v2`, uses the canonical filenames,
carries the canonical `.lintr` unmodified, has `testthat` at **edition 3**,
`pkgdown`, a `LICENSE` and a `NEWS.md`, keeps lint out of the test suite, has
no generated `docs/` under version control, and
whether its `DESCRIPTION` version matches its latest tag — exactly, or as a
`.9xxx` dev version on top of it. A repo with no tags at all is pre-release,
not drifted. Leftover `CRAN-SUBMISSION`/`CRAN-RELEASE` files are noted without
failing, since a submission legitimately carries one while it is pending.
`rhub.yaml` is a sanctioned extra workflow: `rhub::rhub_setup()` writes it and
the release process depends on it. So is guess's `statistical-tests.yml`, the
one bespoke workflow in the fleet worth keeping -- this file said so in prose
while `drift.R` failed the repo for it, which left guess permanently drifted
with nothing to fix.

The edition check earns its place: the table above has always required edition 3,
and nothing verified it. A package can sit on edition 2 — still calling
`context()` and `expect_that(is_a())`, both deprecated — and pass as `tests: yes`.
Three repos were doing exactly that when the check was added. A rule the standard
states but does not audit is a rule the fleet drifts away from silently, which is
the whole failure mode this repo exists to prevent.

## skip_on_cran, and where those tests actually run

Nowhere, by default. `skip_on_cran()` runs a test only when `NOT_CRAN` is
`"true"`, and nothing in the fleet's CI sets it: not
`r-lib/actions/check-r-package`, not `rcmdcheck`, and not `covr` either —
each checked rather than assumed. Across six packages that is 72
`skip_on_cran()` call sites whose tests have never run anywhere, and only
`guess` noticed, which is why it carries a bespoke Monte Carlo workflow.

The `not-cran` input on the check and coverage workflows turns them on. It
defaults to **false**, because switching it on can redden a repo whose
skipped tests were quietly failing — and finding that out one repo at a time,
deliberately, is the point. Turn it on per repo, read what it finds, then
leave it on.

The default is not a recommendation. A `skip_on_cran()` test that runs
nowhere is a test you are not running, and a suite that reports `PASS` while
silently skipping its only evidence of correctness is worse than no suite,
because it is trusted.

## Releasing to CRAN

The checklist is `usethis::use_release_issue()`. It is maintained by the
people who maintain the release tooling itself, so this section does not
restate it — it records only what the fleet adds or interprets. Where the two
disagree, usethis wins and this section gets a PR.

**Before submitting**, the usethis items plus fleet notes:

- `urlchecker::url_check()` — and keep the link-check workflow's weekly run
  beside it; they answer different questions (see above: R's URL database
  never sees a README badge).
- `devtools::check(remote = TRUE, manual = TRUE)`, then
  `devtools::check_win_devel()`. For anything beyond a patch,
  `rhub::rhub_setup()` + `rhub::rhub_check()` — R-hub v2 runs in the
  package's own repo, which is why `rhub.yaml` is a sanctioned extra
  workflow rather than drift.
- Reverse dependencies: `devtools::revdep()` first — most fleet packages
  have none, and the answer decides whether
  `revdepcheck::revdep_check(num_workers = 4)` is a step or a no-op. Keep
  `revdep/` out of git and out of the tarball.
- Spelling: `usethis::use_spell_check()` gives `spelling` in Suggests,
  `Language:` in DESCRIPTION, `inst/WORDLIST`, and a `tests/spelling.R`.
  That test is allowed in the suite while the lint test is banned because it
  is non-erroring by convention and WORDLIST is content, not style — a CRAN
  machine's dictionary version cannot fail your build.
- `cran-comments.md` (from `usethis::use_cran_comments()`): test
  environments, `0 errors | 0 warnings | N notes` with every NOTE explained,
  and a reverse-dependency line even when it is "there are none".

**Submission and after:**

- `devtools::submit_cran()` writes `CRAN-SUBMISSION`; it lives in the repo
  exactly as long as the submission is pending. On acceptance,
  `usethis::use_github_release()` consumes and deletes it. Neither it nor
  the legacy `CRAN-RELEASE` survives a release — `drift.R` notes stragglers.
- Tag `vX.Y.Z` (the version rule above), then
  `usethis::use_dev_version(push = TRUE)`: DESCRIPTION goes to `x.y.z.9000`
  and NEWS.md gains a `# pkgname (development version)` header. That pair is
  what the drift audit's `.9xxx` carve-out encodes; a repo that releases
  without the dev bump shows as drifted until it does one or the other.

## What is deliberately not here

- **A package template.** `usethis::create_package()` and `rcompendium` already
  do this, and better.
- **A conformance CLI.** `R CMD check --as-cran`, `lintr` and `goodpractice`
  cover the per-package checks. `pkgcheck` is worth knowing about but cannot
  serve as our standard: it is extensible via `extra_env` yet its built-in
  checks cannot be disabled, and `pkgchk_branch_is_master` alone fails every
  repo here.
- **Shared roxygen or pkgdown config.** There is no import mechanism for these
  the way `py_canon.sphinx` works for Sphinx, and faking one with a copied file
  would just be drift again. (The `.lintr` is the deliberate exception: it too
  is a copy, but the lint workflow diffs it against canon on every run, which
  a roxygen or pkgdown config has no equivalent of.)
