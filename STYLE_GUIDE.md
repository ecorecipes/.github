# ecorecipes Julia Style Guide

Shared engineering conventions for all Julia packages under `github.com/ecorecipes`.

## 1. Repository Layout

- **Root**: `Project.toml`, `README.md`, `LICENSE`, `CHANGELOG.md`, `CITATION.cff`, `CONTRIBUTING.md`, `.gitignore`. No stray scratch files (`.DS_Store`, `PROMPT.md`, `build/`, `batch_d_*.jl`, `theory_alignment.md`).
- **Source**: `src/<Pkg>.jl` defines the module, `using`/`import`, `export`, `public`, and `include`s in that order; one topic per file.
- **Extensions**: `ext/<Pkg><Dep>Ext.jl` for weak dependencies.
- **Tests**: `test/runtests.jl` includes `test_<topic>.jl`, `test_aqua.jl`, and `test_jet.jl`; helpers live in `test/support/` and fixtures in `test/fixtures/`.
- **Docs & Vignettes**: `docs/` (Documenter), `vignettes/NN_topic/` (Quarto with `vignettes/Project.toml` and `_quarto.yml`), `validation/`, `benchmark/`, `proofs/` (Lean).
- **Shared files**: Reusable CI workflows, vignette scripts, and org-wide ADRs live in `ecorecipes/.github` and are called or linked rather than copied.

## 2. Julia Compatibility & Registry

- Minimum Julia version: `julia = "1.13"` in `[compat]`.
- Packages are installed via [EcorecipesRegistry](https://github.com/ecorecipes/EcorecipesRegistry) rather than per-URL `Pkg.add(url=...)` chains.

## 3. Formatting

- **Formatter**: [Runic.jl](https://github.com/fredrikekre/Runic.jl) (`Runic.main(["--check", "--diff", "."])` in CI). Do not keep `.JuliaFormatter.toml`.
- Keep docstrings and comments at $\le 92$ characters per line.

## 4. Naming & Keyword Vocabulary

- Types and modules in `CamelCase` (keep acronyms capitalized: `PBDM`, `BNGraph`, `NGM`).
- Abstract types start with `Abstract`, except the package's root exception `abstract type <Pkg>Error <: Exception end`.
- Functions in `snake_case` (`!` for mutating, `_` prefix for internals); `camelCase` only when intentionally mirroring an external language (e.g., NetLogo primitives), documented explicitly.
- Standard keyword names:

| Concept | Standard name |
|---|---|
| Random source | `rng::AbstractRNG = Random.default_rng()` (no `seed` kwarg; low-level `rand`-like samplers take `rng` as first positional arg) |
| Continuous time span | `tspan = (t0, t1)` |
| Discrete steps | `n_steps` |
| Replicate runs | `n_reps` |
| Distribution draws | `n_samples` |
| Iteration cap | `maxiter` |
| Tolerances | `atol`, `rtol` (`tol` when scalar) |
| Burn-in | `burnin` |
| Algorithm choice | `alg` (solver object) or `method` (`Symbol`) |
| Initial state | `u0` |
| Verbosity | `verbose::Bool = false` |

## 5. API Surface & Shared Verbs

- Export names users type in tutorials/vignettes; mark remaining supported API `public`.
- Shared verbs have a single owner extended by downstream packages:
  - `EcologicalInterfaces`: `with_parameters`, `apply_action`, `simulate`, `outcome`, `parameter_draws`, `draw_weights`, `marginal`, `evaluate`, `infer`, `posterior`, `sensitivity`, `dominant_eigenvalue`, `perron_eigenvectors`, `next_generation`
  - `CommonSolve`: `solve`, `init`, `step!`
  - `StatsAPI`: `fit`, `predict`, `coef`

## 6. Docstrings & Documentation

- Every exported or `public` name includes a signature, concise summary, `# Arguments` / `# Fields`, `# Keywords`, `# Returns`, `# Examples`, and `# References` (`[Key](@cite)` via `DocumenterCitations` + `docs/src/refs.bib`).
- `docs/make.jl` sets `checkdocs = :exports`, `warnonly = false`, and top-level pages `"Home"`, `"Tutorials"`, `"API Reference"`, `"References"`.

## 7. Tests

- Every package includes `test/test_aqua.jl` (`Aqua.test_all(<Pkg>)`) and `test/test_jet.jl` (`JET.test_package(<Pkg>; target_modules = (<Pkg>,))`).
- Prefer known-answer analytical/published fixtures over shape-only or self-comparison checks.
- Parameter tables transcribed from publications must have a table-driven unit conversion test comparing against the published values.
- Statistical power and p-value functions must include a nominal Type I error ($\alpha \approx 0.05$) size test under $H_0$.

## 8. README Template

Use headings in order (British spelling `Licence`):
`Installation` (`EcorecipesRegistry`), `Quick start` (executed in CI), `Features`, `Tutorials`, `Related packages`, `Citation` (`CITATION.cff`), `Licence`.

## 9. New Vignette Checklist

1. Opens with a plain ecological question and an `EcorecipesRegistry` / `vignettes/Project.toml` install & activation chunk.
2. Every figure has descriptive alt text and a caption; colour is never the sole visual channel.
3. Every numerical value cited in prose is computed inline from code (no hand-typed stale numbers).
4. Self-checks use `@assert` / `@test` so failures abort rendering.
5. Renders cleanly with `error: false`, zero warnings, zero author-local paths, and passes `check_vignettes.jl` + `sync_vignettes.jl --check`.
6. Ends with takeaways, next steps, R/Python equivalents (where relevant), and references.
