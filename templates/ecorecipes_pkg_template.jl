# PkgTemplates.jl generator following the ecorecipes shared style guide.
#
# Usage:
#   julia -e 'using Pkg; Pkg.activate(; temp=true); Pkg.add("PkgTemplates"); include("templates/ecorecipes_pkg_template.jl"); create_ecorecipes_pkg("MyNewPackage")'

using PkgTemplates

function ecorecipes_template(; authors::Vector{String} = ["Simon Frost"])
    return Template(;
        user = "ecorecipes",
        authors = authors,
        julia = v"1.13",
        plugins = [
            License(; name = "MIT"),
            Git(; ssh = false, branch = "main"),
            GitHubActions(; extra_versions = ["1.13", "1"]),
            Documenter{GitHubActions}(),
            Tests(; aqua = true, jet = true),
            Citation(; readme = true),
        ],
    )
end

function create_ecorecipes_pkg(name::AbstractString; dir::AbstractString = pwd(), authors::Vector{String} = ["Simon Frost"])
    t = ecorecipes_template(; authors)
    t(name)
    pkg_root = joinpath(dir, name * ".jl")
    # Replace boilerplate CI.yml with thin caller to ecorecipes/.github
    rollout = joinpath(@__DIR__, "..", "scripts", "rollout_workflows.jl")
    if isfile(rollout) && isdir(pkg_root)
        run(`$(Base.julia_cmd()) $rollout --root=$pkg_root`)
    end
    return pkg_root
end
