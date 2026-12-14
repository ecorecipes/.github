# Roll out thin caller workflows pointing to ecorecipes/.github reusable workflows.
#
# Usage:
#   julia rollout_workflows.jl --root=PATH [--dry-run] [--no-docs] [--readme-doctest] [--vignettes] [--lean]

function main(args)
    root = nothing
    dry_run = "--dry-run" in args
    run_docs = !("--no-docs" in args)
    readme_doctest = "--readme-doctest" in args
    force_vignettes = "--vignettes" in args
    force_lean = "--lean" in args
    for a in args
        startswith(a, "--root=") && (root = normpath(abspath(a[8:end])))
    end
    root === nothing && error("Pass --root=PATH")

    wf_dir = joinpath(root, ".github", "workflows")
    has_docs = run_docs && isfile(joinpath(root, "docs", "make.jl"))
    has_tutorials_sync = has_docs && isdir(joinpath(root, "docs", "src", "tutorials"))
    has_vignettes = force_vignettes || (isdir(joinpath(root, "vignettes")) &&
        any(d -> occursin(r"^\d+_", d), readdir(joinpath(root, "vignettes"))))
    has_lean = force_lean || isdir(joinpath(root, "proofs"))

    ci_yml = """
    name: CI

    on:
      push:
        branches: [main]
        tags: ['*']
      pull_request:
      workflow_dispatch:

    concurrency:
      group: \${{ github.workflow }}-\${{ github.ref }}
      cancel-in-progress: \${{ startsWith(github.ref, 'refs/pull/') }}

    permissions:
      contents: write
      statuses: write

    jobs:
      ci:
        uses: ecorecipes/.github/.github/workflows/ci-julia.yml@main
        with:
          run-docs: $(has_docs ? "true" : "false")
          run-readme-doctest: $(readme_doctest ? "true" : "false")
    """

    vig_yml = """
    name: Vignettes

    on:
      schedule:
        - cron: '0 6 * * 1'
      workflow_dispatch:
      push:
        branches: [main]
        paths:
          - 'vignettes/**'
          - 'src/**'

    concurrency:
      group: \${{ github.workflow }}-\${{ github.ref }}
      cancel-in-progress: true

    jobs:
      vignettes:
        uses: ecorecipes/.github/.github/workflows/vignettes.yml@main
        with:
          render: true
          check-sync: $(has_tutorials_sync ? "true" : "false")
    """

    lean_yml = """
    name: Lean

    on:
      push:
        branches: [main]
        paths:
          - 'proofs/**'
      pull_request:
        paths:
          - 'proofs/**'
      workflow_dispatch:

    jobs:
      lean:
        uses: ecorecipes/.github/.github/workflows/lean.yml@main
    """

    dependabot_yml = """
    version: 2
    updates:
      - package-ecosystem: "github-actions"
        directory: "/"
        schedule:
          interval: "monthly"
    """

    if dry_run
        println("[dry-run] Would write $(joinpath(wf_dir, "CI.yml")) (docs=$has_docs, doctest=$readme_doctest)")
        has_vignettes && println("[dry-run] Would write $(joinpath(wf_dir, "vignettes.yml"))")
        has_lean && println("[dry-run] Would write $(joinpath(wf_dir, "lean.yml"))")
        println("[dry-run] Would write $(joinpath(root, ".github", "dependabot.yml"))")
        return 0
    end

    mkpath(wf_dir)
    existing = Set(readdir(wf_dir))
    for old in ("Documentation.yml", "Docs.yml", "ci.yml")
        if old in existing
            rm(joinpath(wf_dir, old))
        end
    end
    if has_vignettes && ("Vignettes.yml" in existing)
        rm(joinpath(wf_dir, "Vignettes.yml"))
    end
    if has_lean && ("Lean.yml" in existing)
        rm(joinpath(wf_dir, "Lean.yml"))
    end
    write(joinpath(wf_dir, "CI.yml"), ci_yml)
    has_vignettes && write(joinpath(wf_dir, "vignettes.yml"), vig_yml)
    has_lean && write(joinpath(wf_dir, "lean.yml"), lean_yml)
    write(joinpath(root, ".github", "dependabot.yml"), dependabot_yml)
    println("rollout_workflows: updated $(basename(root)) (docs=$has_docs, vignettes=$has_vignettes, lean=$has_lean)")
    return 0
end

if abspath(PROGRAM_FILE) == @__FILE__
    exit(main(ARGS))
end
