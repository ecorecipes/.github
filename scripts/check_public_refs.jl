# Public-sources checker for ecorecipes repositories (zero external dependencies).
#
# Verifies that tracked files do not reference private maintenance notes,
# internal draft directories, or developer machine paths (/Users/<name>).
#
# Usage:
#   julia check_public_refs.jl [PATH...]

module PublicRefs

const PATTERNS = [
    "private" => r"(?<![A-Za-z0-9_])lab/(?:review|wiki)/",
    "machine" => r"/Users/[A-Za-z0-9._-]+",
    "drafts" => r"(?i)upstream-reports|\bdrafts?\b[\s#*/-]*(?:(?:r-inla|inlabru|fmesher|metis)[\s/]*)?\d{3}\b",
]

const EXCLUDED = [
    ".ecorecipes-infra/",
    "dev/check_public_refs.jl",
    "scripts/check_public_refs.jl",
    "dev/release/",
    "dev/split_gpl.sh",
]

excluded(rel) = any(e -> endswith(e, "/") ? startswith(rel, e) : rel == e, EXCLUDED)
istext(bytes) = !any(iszero, bytes)

function references(text::AbstractString)
    found = Tuple{Int, String, String}[]
    for (kind, pattern) in PATTERNS, m in eachmatch(pattern, text)
        line = count(==('\n'), SubString(text, 1, prevind(text, m.offset))) + 1
        push!(found, (line, kind, replace(m.match, r"\s+" => " ")))
    end
    return sort!(found; by = first)
end

function file_references(path)
    bytes = read(path)
    istext(bytes) || return Tuple{Int, String, String}[]
    return references(String(bytes))
end

tracked(paths) = readlines(`git ls-files -- $paths`)

function main(args)
    files = filter(p -> !excluded(p) && isfile(p), tracked(isempty(args) ? ["."] : args))
    counts = Dict{String, Int}()
    for path in files, (line, kind, match) in file_references(path)
        println("$path:$line: $kind: $match")
        counts[kind] = get(counts, kind, 0) + 1
    end
    if isempty(counts)
        println("check_public_refs: OK (0 private references in $(length(files)) tracked files)")
        return 0
    end
    summary = join(("$n $kind" for (kind, n) in sort!(collect(counts))), ", ")
    println("check_public_refs: FAIL ($summary in $(length(files)) tracked files)")
    return 1
end

end

if abspath(PROGRAM_FILE) == @__FILE__
    exit(PublicRefs.main(ARGS))
end
