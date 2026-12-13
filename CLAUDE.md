# Shared Agent Conventions for ecorecipes

Package-specific `CLAUDE.md` files should only document package-specific architecture and invariants; all shared conventions live here.

- **Julia baseline**: Julia 1.13+; install sibling ecosystem packages via `EcorecipesRegistry`.
- **Formatter**: Runic.jl (`Runic.main(["--check", "--diff", "."])`). Never reformat untouched files in a bug-fix PR.
- **Verification**: Always reproduce correctness bugs in Julia with a failing known-answer test before editing `src/`; never weaken, delete, or skip a test to make CI green.
- **Public sources only**: Never commit references to private notes, internal review folders, or developer machine paths (`/Users/...`).
- **Generic numerics**: Avoid hard `Float64(...)` / `Matrix{Float64}` casts in core numerical routines so `ForwardDiff.Dual`, `BigFloat`, and `Measurements` propagate cleanly.
- **Shared primitives**: Delegate NGM $R_0$ calculations to `EcologicalInterfaces.next_generation` and dominant-eigenvalue calculations to `EcologicalInterfaces.dominant_eigenvalue`.
- **Vignettes**: Edit `.qmd` sources, assert all self-checks (`@assert`), re-render `.md`, and sync into `docs/src/tutorials/`.
