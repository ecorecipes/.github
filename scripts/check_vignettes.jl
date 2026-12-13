# Vignette hygiene validator for ecorecipes packages (zero external dependencies).
#
# Checks every vignettes/NN_name/NN_name.qmd and its rendered .md page for:
#   1. Missing rendered .md page
#   2. Staleness (.md commit timestamp older than .qmd commit timestamp, or mtime if untracked)
#   3. Code-chunk drift between .qmd source Julia chunks and rendered .md Julia chunks
#   4. Captured errors, warnings, or solver aborts in rendered output
#   5. Author-local machine paths (/Users/<name>, /home/<name>) in .qmd or .md
#   6. Failing self-check markers (UNEXPECTED, stored_runs_reproduce = false, isapprox = false)
#
# Usage:
#   julia check_vignettes.jl [--root=PATH] [--allow-missing-md] [--warn-only]

function parse_args(args)
    root = normpath(pwd())
    allow_missing = "--allow-missing-md" in args
    warn_only = "--warn-only" in args
    for a in args
        startswith(a, "--root=") && (root = normpath(abspath(a[8:end])))
    end
    return (; root, allow_missing, warn_only)
end

function git_last_commit_time(root::AbstractString, relpath_str::AbstractString)
    try
        out = readchomp(Cmd(`git log -1 --format=%ct -- $relpath_str`; dir = root))
        isempty(out) && return nothing
        return parse(Int, strip(out))
    catch
        return nothing
    end
end

function extract_julia_chunks(text::AbstractString; is_qmd::Bool)
    chunks = String[]
    in_chunk = false
    echo_false = false
    buf = IOBuffer()
    for line in eachline(IOBuffer(text))
        if !in_chunk
            if is_qmd && occursin(r"^```\s*(\{julia\b|julia\s*$)", strip(line))
                in_chunk = true
                echo_false = false
                truncate(buf, 0)
            elseif !is_qmd && occursin(r"^```\s*julia\s*$", strip(line))
                in_chunk = true
                echo_false = false
                truncate(buf, 0)
            end
        else
            if strip(line) == "```"
                in_chunk = false
                if !echo_false
                    code = strip(String(take!(buf)))
                    isempty(code) || push!(chunks, code)
                else
                    take!(buf)
                end
            elseif is_qmd && occursin(r"^#\|\s*", strip(line))
                if occursin(r"^#\|\s*echo:\s*false\b", strip(line)) ||
                        occursin(r"^#\|\s*include:\s*false\b", strip(line))
                    echo_false = true
                end
            else
                println(buf, rstrip(line))
            end
        end
    end
    return chunks
end

const BAD_PATTERNS = [
    ("author-path", r"/Users/[A-Za-z0-9._-]+|/home/[A-Za-z0-9._-]+"),
    ("warning", r"┌ Warning:|Warning:.*@"),
    ("error", r"┌ Error:|ERROR:\s+[A-Za-z]+Error:|LoadError:|MethodError:|UndefVarError:|BoundsError:"),
    ("self-check-fail", r"✗\s*UNEXPECTED|\bUNEXPECTED\b|stored_runs_reproduce\s*=\s*false|isapprox\s*=\s*false"),
]

function scan_patterns(text::AbstractString, path::AbstractString)
    hits = String[]
    for (lineno, line) in enumerate(eachline(IOBuffer(text)))
        for (kind, pat) in BAD_PATTERNS
            m = match(pat, line)
            m === nothing && continue
            push!(hits, "$path:$lineno [$kind]: $(strip(line))")
        end
    end
    return hits
end

function main(args)
    opts = parse_args(args)
    vig = joinpath(opts.root, "vignettes")
    if !isdir(vig)
        println("check_vignettes: no vignettes/ directory in $(opts.root)")
        return 0
    end

    dirs = sort(
        filter(readdir(vig)) do d
            occursin(r"^\d+_", d) && isfile(joinpath(vig, d, d * ".qmd"))
        end
    )
    if isempty(dirs)
        println("check_vignettes: no numbered vignettes found in $vig")
        return 0
    end

    issues = String[]
    for d in dirs
        qmd = joinpath(vig, d, d * ".qmd")
        md = joinpath(vig, d, d * ".md")
        qmd_rel = joinpath("vignettes", d, d * ".qmd")
        md_rel = joinpath("vignettes", d, d * ".md")

        qmd_text = read(qmd, String)
        # Check author paths in .qmd
        for (lineno, line) in enumerate(eachline(IOBuffer(qmd_text)))
            if occursin(r"/Users/[A-Za-z0-9._-]+|/home/[A-Za-z0-9._-]+", line)
                push!(issues, "$qmd_rel:$lineno [author-path]: $(strip(line))")
            end
        end

        if !isfile(md)
            opts.allow_missing || push!(issues, "$md_rel [missing-render]: rendered .md does not exist")
            continue
        end

        # Staleness check
        t_qmd = git_last_commit_time(opts.root, qmd_rel)
        t_md = git_last_commit_time(opts.root, md_rel)
        if t_qmd !== nothing && t_md !== nothing
            if t_md < t_qmd
                push!(issues, "$md_rel [stale-render]: committed .md is older than .qmd in git history")
            end
        elseif mtime(md) < mtime(qmd)
            push!(issues, "$md_rel [stale-render]: .md mtime is older than .qmd")
        end

        md_text = read(md, String)
        append!(issues, scan_patterns(md_text, md_rel))

        # Code-chunk drift check
        qmd_chunks = extract_julia_chunks(qmd_text; is_qmd = true)
        md_chunks = extract_julia_chunks(md_text; is_qmd = false)
        if qmd_chunks != md_chunks
            push!(
                issues,
                "$md_rel [chunk-drift]: rendered Julia code chunks ($(length(md_chunks))) differ from .qmd source ($(length(qmd_chunks)))"
            )
        end
    end

    if isempty(issues)
        println("check_vignettes: OK ($(length(dirs)) vignette(s) checked, 0 issues)")
        return 0
    end

    println("check_vignettes: found $(length(issues)) issue(s) across $(length(dirs)) vignette(s):")
    for msg in issues
        println("  ", msg)
    end
    return opts.warn_only ? 0 : 1
end

if abspath(PROGRAM_FILE) == @__FILE__
    exit(main(ARGS))
end
