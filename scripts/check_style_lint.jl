# Automated style linter for ecorecipes Julia packages (report-only by default; --strict exits 1).
#
# Checks:
#   1. Stray root files (.DS_Store, PROMPT.md, batch_d_*.jl, build/, theory_alignment.md)
#   2. Missing standard root files (LICENSE, Project.toml, README.md)
#   3. Missing test/test_aqua.jl or test/test_jet.jl
#   4. `abstract type` declarations without `Abstract` prefix (except `<Pkg>Error`)
#   5. Public functions accepting a `seed` keyword instead of `rng`
#   6. Presence of `<Pkg>Error <: Exception` root exception type
#
# Usage:
#   julia check_style_lint.jl [--root=PATH] [--strict]

const STRAY_ROOT_PATTERNS = [
    r"^\.DS_Store$",
    r"^PROMPT\.md$",
    r"^batch_d_.*\.jl$",
    r"^build$",
    r"^theory_alignment\.md$",
    r"^\.JuliaFormatter\.toml$",
]

function package_name(root::AbstractString)
    proj = joinpath(root, "Project.toml")
    isfile(proj) || return nothing
    for line in eachline(proj)
        m = match(r"^name\s*=\s*\"([^\"]+)\"", strip(line))
        m !== nothing && return String(m.captures[1])
    end
    return nothing
end

function main(args)
    root = normpath(pwd())
    strict = "--strict" in args
    for a in args
        startswith(a, "--root=") && (root = normpath(abspath(a[8:end])))
    end

    pkg = package_name(root)
    findings = String[]

    # 1. Root checks
    for entry in readdir(root)
        for pat in STRAY_ROOT_PATTERNS
            occursin(pat, entry) && push!(findings, "[stray-root] $entry")
        end
    end
    for req in ("LICENSE", "README.md", "Project.toml")
        isfile(joinpath(root, req)) || push!(findings, "[missing-file] $req")
    end

    # 2. Test checks
    test_dir = joinpath(root, "test")
    if isdir(test_dir)
        isfile(joinpath(test_dir, "test_aqua.jl")) || push!(findings, "[missing-test] test/test_aqua.jl")
        isfile(joinpath(test_dir, "test_jet.jl")) || push!(findings, "[missing-test] test/test_jet.jl")
    end

    # 3. Source checks
    src_dir = joinpath(root, "src")
    has_root_error = false
    if isdir(src_dir)
        for (dir, _, files) in walkdir(src_dir), f in files
            endswith(f, ".jl") || continue
            p = joinpath(dir, f)
            rel = relpath(p, root)
            for (lineno, line) in enumerate(eachline(p))
                m_abs = match(r"^\s*abstract\s+type\s+([A-Za-z_][A-Za-z0-9_]*)", line)
                if m_abs !== nothing
                    tname = m_abs.captures[1]
                    if pkg !== nothing && tname == "$(pkg)Error"
                        has_root_error = true
                    elseif !startswith(tname, "Abstract") && !endswith(tname, "Error")
                        push!(findings, "[abstract-prefix] $rel:$lineno: abstract type $tname")
                    end
                end
                if occursin(r"^\s*function\s+[a-z][A-Za-z0-9_!]*\([^)]*;\s*[^)]*\bseed\b", line)
                    push!(findings, "[seed-kwarg] $rel:$lineno: $(strip(line))")
                end
            end
        end
    end
    if pkg !== nothing && !has_root_error
        push!(findings, "[error-root] missing `abstract type $(pkg)Error <: Exception end`")
    end

    if isempty(findings)
        println("check_style_lint: OK (0 findings for $(pkg === nothing ? basename(root) : pkg))")
        return 0
    end
    println("check_style_lint: $(length(findings)) finding(s) for $(pkg === nothing ? basename(root) : pkg):")
    for f in findings
        println("  ", f)
    end
    return strict ? 1 : 0
end

if abspath(PROGRAM_FILE) == @__FILE__
    exit(main(ARGS))
end
