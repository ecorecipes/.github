# Contributing to ecorecipes

Thank you for contributing to the [ecorecipes](https://github.com/ecorecipes) Julia ecosystem!

## Quick Start

1. Use Julia **1.13+** and add the ecosystem registry:
   ```julia
   using Pkg
   Pkg.Registry.add(RegistrySpec(url = "https://github.com/ecorecipes/EcorecipesRegistry.git"))
   ```
2. Follow the conventions in [STYLE_GUIDE.md](STYLE_GUIDE.md) (Runic formatting, `test_aqua.jl`, `test_jet.jl`, known-answer tests, and vignette checklist).
3. Keep behavioral bug fixes in separate commits/PRs from formatting-only or documentation-only changes.
4. Before opening a pull request:
   - Run the full test suite: `julia --project -e 'using Pkg; Pkg.test()'`
   - Check Runic formatting: `julia -e 'using Pkg; Pkg.activate(; temp=true); Pkg.add("Runic"); using Runic; exit(Runic.main(["--check", "--diff", "."]))'`
   - If you edited a vignette `.qmd`, re-render and run `check_vignettes.jl` + `sync_vignettes.jl --check`.
