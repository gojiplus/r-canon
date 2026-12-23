# r-canon

One versioned standard for the fleet's R packages, and the reusable workflows
that keep them on it without copy-paste.

**The standard:** [STANDARD.md](STANDARD.md) — CRAN-shaped `R CMD check` across
five platforms, testthat, roxygen2, pkgdown, semantic versions matching tags.
Changing the fleet's mind is a pull request to that file.

[Implementation guidance](STANDARD.md#implementation-guidance) covers modern R
validation and structured conditions, building on Posit's R development skills
and *R Packages*. These are review defaults, not dependency mandates or new
automated drift checks.

**The machinery:** five reusable workflows. Repos reference them in a few
lines; all the logic lives here, so a fix propagates on the next run.

| Workflow | What it does |
|---|---|
| `reusable-check.yml` | `R CMD check` on Ubuntu release/devel/oldrel-1, macOS, Windows |
| `reusable-pkgdown.yml` | Builds the site on every push and PR; publishes it to GitHub Pages from the default branch |
| `reusable-coverage.yml` | Runs `covr`; uploads to Codecov when a token exists, keeps an artifact when it doesn't |
| `reusable-link-check.yml` | Runs `lychee` over README, NEWS, DESCRIPTION, vignettes and `R/`, weekly as well as on push |
| `reusable-lint.yml` | Checks the repo's `.lintr` is the canonical one, then runs `lintr` |

## Adopting a repo

```bash
tools/adopt.sh ~/Documents/GitHub/mypackage
```

Writes the five shims and the canonical `.lintr`, removes whatever CI was
there before along with any `test-pkg-style.R` (lint lives in CI, not the test
suite), and stages the result without committing — look at the diff first,
especially for a repo whose bespoke workflows are worth reading before they go.

By hand it is five files plus the copied `.lintr`:

```yaml
# .github/workflows/R-CMD-check.yml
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

The other four are in [STANDARD.md](STANDARD.md).

## The fleet

[`FLEET`](FLEET) lists the repos this standard watches — an entry means
monitored, not conforming. [`docs/fleet-inventory.md`](docs/fleet-inventory.md)
is the census: what is on CRAN under whose name, what drifted on census day,
and what is out of scope with reasons. A weekly CI job clones `FLEET` and
writes the current drift table to the run summary.

## Review a package locally

Install the review tools once in your development library.

```r
install.packages(c("lintr", "goodpractice", "desc", "xml2", "pkgload"))
```

```bash
Rscript --vanilla tools/review.R /path/to/package
```

Omit the directory to review the current package. Run on trusted code only.
The review loads the checkout with `pkgload`, including its startup code,
so imports and internal functions resolve against the version under review.
It skips compilation and attachment. If loading fails, the script reports
the failure and limits the object usage check to unused local variables.
The script checks names, imports and implicit count tolerances in package
code. It looks for unused and unreachable code and reports repeated
function bodies across files. Findings are advisory. The script exits with an
error if a check cannot run. See [the standard](STANDARD.md) for exceptions.
This command leaves package files, dependencies and CI unchanged.

## Checking for drift

```bash
Rscript tools/drift.R ~/Documents/GitHub
```

`drift.R` requires the CRAN package `yaml`. It parses actual job references rather than matching text in comments.

Audits every R package under a directory and exits non-zero if any has drifted —
wrong workflow filenames, unpinned or missing references, a modified `.lintr`,
lint in the test suite, no testthat edition 3, no pkgdown config, no LICENSE or
NEWS.md, a DESCRIPTION version that matches no tag, generated `docs/` under
version control, or leftover bespoke workflows.

## Why this is smaller than py-canon

[py-canon](https://github.com/gojiplus/py-canon) carries a copier template,
reusable workflows, shared Sphinx config, and a conformance CLI, because Python
had no shared answer for any of it. R does. `usethis` and `rcompendium` scaffold
packages; `r-lib/actions` runs the CI steps; `pkgdown` builds sites; `lintr` and
`goodpractice` check style; `R CMD check --as-cran` is the bar.

The one thing R has no answer for is keeping a *set* of repos on one standard,
because `r-lib/actions` ships example workflows to **copy** rather than
workflows to **reference**. Copies drift — across nine repos here there were
five different filenames for the same job, one repo with no CI at all, and one
running six bespoke workflows. That gap is all this repo fills.

## Versioning

Tags version the workflows together. Repos reference the moving major tag `v2`.
Breaking requirement changes use a new major channel with migration guidance.
Each release is recorded in [CHANGELOG.md](CHANGELOG.md). Promotion requires
successful CI for the target default-branch commit. Record the resolved commit
when reporting conformance; a moving tag alone is not a reproducible identity.

[Authority and conformance](STANDARD.md#authority-and-conformance) describes
which requirements the drift audit checks and which require consumer runs.
