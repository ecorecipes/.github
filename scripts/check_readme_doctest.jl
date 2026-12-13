# Execute fenced ```julia Quick Start blocks in README.md as doctests.
#
# Skips installation snippets (blocks containing Pkg.add / Pkg.Registry.add / Pkg.develop)
# and blocks explicitly annotated with `<!-- nodoc -->` on the preceding line.
#
# Usage:
#   julia --project=. check_readme_doctest.jl [README_PATH]

function extract_readme_blocks(path::AbstractString)
    blocks = Tuple{Int, String}[]
    in_block = false
    skip_next = false
    start_line = 0
    buf = IOBuffer()
    for (lineno, line) in enumerate(eachline(path))
        s = strip(line)
        if !in_block
            if occursin("<!-- nodoc -->", s)
                skip_next = true
                continue
            end
            if s == "```julia"
                in_block = true
                start_line = lineno + 1
                truncate(buf, 0)
            elseif !isempty(s)
                skip_next = false
            end
        else
            if s == "```"
                in_block = false
                code = String(take!(buf))
                if !skip_next && !is_install_block(code)
                    push!(blocks, (start_line, code))
                end
                skip_next = false
            else
                println(buf, line)
            end
        end
    end
    return blocks
end

function is_install_block(code::AbstractString)
    return occursin(r"Pkg\.(?:add|develop|Registry\.add|instantiate)\b", code)
end

function main(args)
    readme = isempty(args) ? joinpath(pwd(), "README.md") : args[1]
    if !isfile(readme)
        println("check_readme_doctest: $readme not found; skipping")
        return 0
    end
    blocks = extract_readme_blocks(readme)
    if isempty(blocks)
        println("check_readme_doctest: no executable Julia blocks found in $readme")
        return 0
    end
    sandbox = Module(:ReadmeDoctestSandbox)
    failures = 0
    for (idx, (line, code)) in enumerate(blocks)
        try
            Base.include_string(sandbox, code, "$readme:$line")
            println("check_readme_doctest: block #$idx (line $line) OK")
        catch err
            failures += 1
            println("check_readme_doctest: block #$idx (line $line) FAILED:")
            showerror(stdout, err, catch_backtrace())
            println()
        end
    end
    if failures > 0
        println("check_readme_doctest: $failures/$(length(blocks)) block(s) failed")
        return 1
    end
    println("check_readme_doctest: all $(length(blocks)) block(s) passed")
    return 0
end

if abspath(PROGRAM_FILE) == @__FILE__
    exit(main(ARGS))
end
