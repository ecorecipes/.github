# Canonical vignette-to-Documenter sync script for ecorecipes packages.
#
# Copies rendered vignettes (vignettes/NN_name/NN_name.md + NN_name_files/) into
# docs/src/tutorials/ so Documenter can serve them.
#
# Usage:
#   julia sync_vignettes.jl [--root=PATH]          # sync
#   julia sync_vignettes.jl [--root=PATH] --check  # exit 1 if docs/src/tutorials is stale

function parse_root(args)
    for a in args
        startswith(a, "--root=") && return normpath(abspath(a[8:end]))
    end
    return normpath(pwd())
end

function vignette_dirs(vig_dir::AbstractString)
    isdir(vig_dir) || return String[]
    return sort(
        filter(readdir(vig_dir)) do d
            return occursin(r"^\d+_", d) && isfile(joinpath(vig_dir, d, d * ".md"))
        end
    )
end

function files_under(dir::AbstractString)
    out = Dict{String, Vector{UInt8}}()
    isdir(dir) || return out
    for (root, _, files) in walkdir(dir), f in files
        p = joinpath(root, f)
        out[relpath(p, dir)] = read(p)
    end
    return out
end

function rewrite_sibling_links(text::AbstractString)
    return replace(text, r"\]\(\.\./(\d+_[A-Za-z0-9_]+)/\1\.(md|qmd)\)" => s"](\1.md)")
end

function documenter_html(text::AbstractString)
    out = IOBuffer()
    prose = IOBuffer()
    function flush_prose()
        s = String(take!(prose))
        s = replace(s, r"<span[^>]*>(.*?)</span>"s => s"\1")
        s = replace(
            s,
            r"^[ \t]*(?:<div\b[^>]*>|</div>)[ \t]*$"m =>
                tag -> "```@raw html\n" * strip(tag) * "\n```"
        )
        return print(out, s)
    end
    fence = ""
    for line in eachline(IOBuffer(text); keep = true)
        m = match(r"^[ \t]*(`{3,}|~{3,})", line)
        if isempty(fence)
            if m === nothing
                print(prose, line)
            else
                flush_prose()
                fence = m.captures[1]
                print(out, line)
            end
        else
            print(out, line)
            if m !== nothing && strip(line) == m.captures[1] &&
                    first(m.captures[1]) == first(fence) &&
                    length(m.captures[1]) >= length(fence)
                fence = ""
            end
        end
    end
    flush_prose()
    return String(take!(out))
end

tutorial_markdown(text::AbstractString) = documenter_html(rewrite_sibling_links(text))

function main(args)
    root = parse_root(args)
    vig = joinpath(root, "vignettes")
    out = joinpath(root, "docs", "src", "tutorials")
    check = "--check" in args

    dirs = vignette_dirs(vig)
    if isempty(dirs)
        println("sync_vignettes: no rendered vignettes found in $vig")
        return 0
    end

    stale = String[]
    expected = Set{String}()
    for d in dirs
        md_src = joinpath(vig, d, d * ".md")
        md_dst = joinpath(out, d * ".md")
        push!(expected, d * ".md")
        asset_suffixes = ("_files", "_figures")
        for sfx in asset_suffixes
            isdir(joinpath(vig, d, d * sfx)) && push!(expected, d * sfx)
        end
        if check
            expected_md = tutorial_markdown(read(md_src, String))
            (isfile(md_dst) && read(md_dst, String) == expected_md) ||
                push!(stale, d * ".md")
            for sfx in asset_suffixes
                a_src = joinpath(vig, d, d * sfx)
                a_dst = joinpath(out, d * sfx)
                files_under(a_src) == files_under(a_dst) || push!(stale, d * sfx * "/")
            end
        else
            mkpath(out)
            write(md_dst, tutorial_markdown(read(md_src, String)))
            for sfx in asset_suffixes
                a_src = joinpath(vig, d, d * sfx)
                a_dst = joinpath(out, d * sfx)
                rm(a_dst; recursive = true, force = true)
                isdir(a_src) && cp(a_src, a_dst)
            end
        end
    end

    if isdir(out)
        for f in readdir(out)
            f == ".gitkeep" && continue
            f in expected && continue
            if check
                push!(stale, "orphan: " * f)
            else
                rm(joinpath(out, f); recursive = true, force = true)
            end
        end
    end

    if check
        if isempty(stale)
            println("sync_vignettes: docs/src/tutorials is up to date ($(length(dirs)) vignettes)")
            return 0
        else
            println("sync_vignettes: docs/src/tutorials is stale:")
            foreach(s -> println("  ", s), stale)
            return 1
        end
    else
        println("sync_vignettes: synced $(length(expected)) item(s) into docs/src/tutorials")
        return 0
    end
end

if abspath(PROGRAM_FILE) == @__FILE__
    exit(main(ARGS))
end
