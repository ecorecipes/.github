# ecorecipes/.github

Central organization infrastructure, reusable GitHub Actions workflows, shared vignette tooling, style guide, and architecture decision records for [github.com/ecorecipes](https://github.com/ecorecipes).

## Reusable Workflows

| Workflow | Purpose |
|---|---|
| `.github/workflows/ci-julia.yml` | Julia `1.13` + `1` test matrix (`ubuntu-latest`, `macos-latest`, `windows-latest`), `EcorecipesRegistry` setup, Runic formatting check, Documenter build/deploy, public-sources check, and optional README Quick Start doctest |
| `.github/workflows/vignettes.yml` | Quarto vignette rendering (`error: false`), hygiene validation (staleness, chunk drift, warnings/errors, self-checks, machine paths), and `docs/src/tutorials` sync verification |
| `.github/workflows/lean.yml` | Lean 4 / Lake proof verification for repositories with `proofs/` |
| `.github/workflows/tagbot.yml` | Automated release tagging via `EcorecipesRegistry` |
| `.github/workflows/compathelper.yml` | Automated `[compat]` bump PRs |

### Minimal Package `CI.yml`

```yaml
name: CI
on:
  push:
    branches: [main]
    tags: ['*']
  pull_request:
  workflow_dispatch:
concurrency:
  group: ${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: ${{ startsWith(github.ref, 'refs/pull/') }}
permissions:
  contents: write
  statuses: write
jobs:
  ci:
    uses: ecorecipes/.github/.github/workflows/ci-julia.yml@main
```

## Shared Scripts (`scripts/`)

- `scripts/render_vignettes.jl` — canonical Quarto renderer (`--root=PATH`, `--md-only`, `--strict`)
- `scripts/sync_vignettes.jl` — canonical `vignettes/` → `docs/src/tutorials/` synchronizer (`--check` for CI)
- `scripts/check_vignettes.jl` — staleness, chunk-drift, warning/error, self-check, and author-path validator
- `scripts/check_public_refs.jl` — verifies tracked files cite only public sources
- `scripts/check_readme_doctest.jl` — executes README Julia Quick Start blocks
- `scripts/check_style_lint.jl` — org-wide style and layout linter
- `scripts/rollout_workflows.jl` — rewrites package workflows to thin callers of this repository

## Documentation & Standards

- [STYLE_GUIDE.md](STYLE_GUIDE.md) — shared Julia style guide, README/docs/test templates, and vignette acceptance checklist
- [CONTRIBUTING.md](CONTRIBUTING.md) — contributor workflow and pull-request standards
- [CLAUDE.md](CLAUDE.md) — shared AI-assistant maintenance conventions
- [adrs/](adrs/README.md) — centralized shared architecture decision records (ADRs 0001–0030)
- [templates/ecorecipes_pkg_template.jl](templates/ecorecipes_pkg_template.jl) — `PkgTemplates.jl` package generator

## Licence

MIT — see [LICENSE](LICENSE).
