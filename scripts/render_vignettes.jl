# Canonical Quarto vignette renderer for ecorecipes packages.
#
# Renders vignettes/NN_name/NN_name.qmd to GitHub-flavored Markdown (and optionally
# HTML and PDF via Pandoc/LuaLaTeX), executing code ONCE.
#
# Usage:
#   julia render_vignettes.jl [--root=PATH] [--md-only] [--no-execute] [--strict] [PREFIX...]

function parse_options(args)
    root = normpath(pwd())
    md_only = false
    no_execute = false
    strict = false
    wanted = String[]
    for a in args
        if startswith(a, "--root=")
            root = normpath(abspath(a[8:end]))
        elseif a == "--md-only"
            md_only = true
        elseif a == "--no-execute"
            no_execute = true
        elseif a == "--strict"
            strict = true
        elseif !startswith(a, "--")
            push!(wanted, a)
        else
            error("Unknown flag: $a")
        end
    end
    return (; root, md_only, no_execute, strict, wanted)
end

function vignette_dirs(vig_dir::AbstractString, wanted::Vector{String})
    isdir(vig_dir) || return String[]
    return sort(
        filter(readdir(vig_dir)) do d
            return occursin(r"^\d+_", d) && isfile(joinpath(vig_dir, d, d * ".qmd")) &&
                (isempty(wanted) || any(w -> startswith(d, w), wanted))
        end
    )
end

function tex_path()
    Sys.which("lualatex") === nothing || return ENV["PATH"]
    for base in (
            joinpath(homedir(), "Library", "TinyTeX", "bin"),
            joinpath(homedir(), ".TinyTeX", "bin"),
            joinpath(get(ENV, "APPDATA", homedir()), "TinyTeX", "bin"),
        )
        isdir(base) || continue
        for d in readdir(base; join = true)
            isdir(d) || continue
            any(startswith("lualatex"), readdir(d)) &&
                return string(d, Sys.iswindows() ? ';' : ':', ENV["PATH"])
        end
    end
    error("lualatex not found; pass --md-only or install TinyTeX (`quarto install tinytex`)")
end

function font_installed(name::AbstractString)
    Sys.which("fc-list") === nothing && return false
    return !isempty(readchomp(`fc-list $name`))
end

function pdf_fonts(root::AbstractString)
    text = font_installed("STIX Two Text") && font_installed("STIX Two Math")
    vars = text ? [
        "-V", "mainfont=STIX Two Text", "-V", "sansfont=STIX Two Text",
        "-V", "mathfont=STIX Two Math", "-V", "mainfontfallback=STIX Two Math:",
        "-V", "sansfontfallback=STIX Two Math:",
    ] : String[]
    for mono in ("JuliaMono", "Menlo", "DejaVu Sans Mono")
        if font_installed(mono)
            append!(vars, ["-V", "monofont=$mono", "-V", "monofontoptions=Scale=MatchLowercase"])
            break
        end
    end
    return vars
end

function split_markdown(text::AbstractString)
    lines = split(text, '\n')
    m = match(r"^#\s+(.*)$", lines[1])
    m === nothing && error("the Markdown does not start with a title heading")
    title = String(strip(m.captures[1]))
    i = 2
    author = ""
    if i <= length(lines) && !isempty(strip(lines[i]))
        author = String(strip(lines[i]))
        i += 1
    end
    while i <= length(lines) && isempty(strip(lines[i]))
        i += 1
    end
    if i <= length(lines) && startswith(lines[i], "- [")
        while i <= length(lines) && !isempty(strip(lines[i]))
            i += 1
        end
    end
    return title, author, join(lines[i:end], '\n')
end

retarget_links(body::AbstractString, ext::AbstractString) =
    replace(body, r"\]\(\.\./(\d+_[A-Za-z0-9_]+)/\1\.(?:md|qmd)\)" => SubstitutionString("](../\\1/\\1.$ext)"))

function markdown_images(text::AbstractString)
    return replace(text, r"<img\b([^>]*?)/>"s => function (tag)
        sm = match(r"src=\"([^\"]+)\"", tag)
        sm === nothing && return tag
        am = match(r"alt=\"([^\"]*)\"", tag)
        alt = am === nothing ? "" : replace(am.captures[1], '\n' => ' ')
        return "![$alt]($(sm.captures[1]))"
    end)
end

function pandoc(dir, body, args)
    cmd = Cmd(`quarto pandoc --from gfm+tex_math_dollars $args`; dir)
    open(pipeline(cmd; stdout = stdout, stderr = stderr), "w") do io
        write(io, body)
    end
    return nothing
end

function render_one(vig::AbstractString, d::AbstractString, opts, fontvars)
    dir = joinpath(vig, d)
    support = joinpath(vig, "_pandoc")
    qmd = d * ".qmd"
    md = joinpath(dir, d * ".md")
    times = Dict{String, Float64}()

    if !opts.no_execute
        extra = opts.strict ? ["-M", "error:false"] : String[]
        cmd = Cmd(`quarto render $qmd --to gfm --quiet $extra`; dir)
        times["md"] = @elapsed run(cmd)
        if isfile(md) && occursin("Precompiling packages", read(md, String))
            @info "$d: precompilation output captured; re-rendering once"
            times["md"] += @elapsed run(cmd)
        end
        isfile(md) || error("$d.md was not written")
        write(md, markdown_images(read(md, String)))
    end

    if !opts.md_only && isdir(support)
        title, author, body = split_markdown(read(md, String))
        meta = [
            "--metadata", "title=$title", "--metadata", "author=$author",
            "--standalone", "--toc", "--toc-depth=3", "--shift-heading-level-by=-1",
        ]
        css = joinpath(support, "vignette.css")
        html_args = [meta..., "--metadata", "lang=en-GB", "--to", "html5", "--embed-resources", "--mathml", "--output", d * ".html"]
        isfile(css) && append!(html_args, ["--css", css])
        times["html"] = @elapsed pandoc(dir, retarget_links(body, "html"), html_args)

        hdr = joinpath(support, "header.tex")
        pdf_args = [
            meta..., "--pdf-engine=lualatex", "--number-sections",
            "-V", "documentclass=scrartcl", "-V", "papersize=a4",
            "-V", "colorlinks=true", "-V", "linkcolor=blue", "-V", "urlcolor=blue",
            fontvars..., "--output", d * ".pdf",
        ]
        isfile(hdr) && append!(pdf_args, ["--include-in-header", hdr])
        times["pdf"] = @elapsed pandoc(dir, retarget_links(body, "pdf"), pdf_args)
    end
    return times
end

function main(args)
    opts = parse_options(args)
    vig = joinpath(opts.root, "vignettes")
    dirs = vignette_dirs(vig, opts.wanted)
    if isempty(dirs)
        println("render_vignettes: no vignettes found in $vig")
        return 0
    end

    haskey(ENV, "QUARTO_JULIA") || (ENV["QUARTO_JULIA"] = first(Base.julia_cmd().exec))
    fontvars = String[]
    if !opts.md_only
        ENV["PATH"] = tex_path()
        fontvars = pdf_fonts(opts.root)
    end

    if !opts.no_execute && isfile(joinpath(vig, "Project.toml"))
        run(`$(Base.julia_cmd()) --project=$vig -e 'using Pkg; Pkg.develop(PackageSpec(path = "'$(opts.root)'")); Pkg.instantiate(); Pkg.precompile()'`)
    end

    total = @elapsed for d in dirs
        t = render_one(vig, d, opts, fontvars)
        println(rpad(d, 56), join(("$k $(round(t[k]; digits = 1)) s" for k in ("md", "html", "pdf") if haskey(t, k)), ", "))
    end
    println("render_vignettes: rendered $(length(dirs)) vignette(s) in $(round(total; digits = 1)) s")
    return 0
end

if abspath(PROGRAM_FILE) == @__FILE__
    exit(main(ARGS))
end
