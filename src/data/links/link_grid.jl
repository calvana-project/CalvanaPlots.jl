# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# Which sources link to which targets, free of any plotting library: the grid a matrix of
# links draws, and the links a compiled chip declares, from each Activity to what runs it.

"""
    _link_grid(sources, targets, source_names, target_names)
        -> @NamedTuple{columns::Vector{String}, rows::Vector{String},
                       links::Vector{Tuple{Int,Int}}}

Return the grid of the links from `sources[k]` to `targets[k]`, one link per entry: the
sources as columns and the targets as rows, each named once, and each link once, as its
column and its row, sorted by row and then by column.

The columns are `source_names` and the rows `target_names`, in their order, each name once,
which may name some that no link has; `nothing` gives the names the links have, in the order
they first appear. A link naming a source or a target the names given leave out adds it
after them, with a warning, since the names given are likely missing it. Names are compared
as written, `string` of each.

Throws `DimensionMismatch` for `targets` with not one per source.
"""
function _link_grid(sources, targets, source_names, target_names)
    length(targets) == length(sources) || throw(
        DimensionMismatch(
            "$(length(targets)) targets for $(length(sources)) sources; expected one of " *
            "each per link",
        ),
    )
    from = String[string(source) for source in sources]
    to = String[string(target) for target in targets]
    columns = _link_names(from, source_names, "source")
    rows = _link_names(to, target_names, "target")
    column = Dict(name => k for (k, name) in enumerate(columns))
    row = Dict(name => k for (k, name) in enumerate(rows))
    links = sort!(unique!([(column[a], row[b]) for (a, b) in zip(from, to)]); by=reverse)
    return (; columns, rows, links)
end

"""
    _link_names(found::Vector{String}, given, kind::AbstractString) -> Vector{String}

Return the names of one side of a grid: `given`, each once, followed by any name of `found`
it leaves out, with a warning naming them, or where `given` is `nothing`, the names of
`found` in the order they first appear. `kind` says which side, `source` or `target`.
"""
function _link_names(found::Vector{String}, given, kind::AbstractString)
    given === nothing && return unique(found)
    names = unique!(String[string(name) for name in given])
    missing_names = setdiff(unique(found), names)
    isempty(missing_names) || @warn "a link names the $(kind)s " *
        "$(join(repr.(missing_names), ", ")), which the $(kind) names given leave out; " *
        "they are drawn after them"
    return append!(names, missing_names)
end

"""
    _chip_links(chip::CompiledChip, catalog::CompiledCatalog, selection)
        -> @NamedTuple{sources::Vector{String}, targets::Vector{String},
                       source_names::Vector{String}, target_names::Vector{String}}

Return the links a compiled chip declares, from each *Activity* to each target where some
*Tile* runs it: one entry per link, every declared *Activity* among `source_names`, in the
order the vocabulary codes them, whether or not a target runs it. The targets are each
*Leaf*, in the order of the tree, where `selection` is `nothing`; otherwise the groups of
`selection`, as [`_tile_groups`](@ref) takes it, in its order, a group linked to every
*Activity* one of its *Tiles* runs.
"""
function _chip_links(chip::CompiledChip, catalog::CompiledCatalog, selection)
    source_names = String[string(name) for name in declared_symbols(catalog, ActivityName)]
    if selection === nothing
        # The Tiles number the Leaves in the order of the tree, so their first Tiles do too.
        leaves = [leafpath(catalog, tile) for tile in 1:ntiles(chip)]
        tiles = findall(!isnothing, leaves)
        target_names = unique(String[string(leaves[tile]) for tile in tiles])
        groups = indexin(String[string(leaves[tile]) for tile in tiles], target_names)
    else
        (; tiles, groups, names) = _tile_groups(catalog, selection)
        _check_tile_numbers(tiles, ntiles(chip))
        target_names = names
    end
    runs = activity_map(chip)
    linked = Set{Tuple{Int,Int}}()
    for (tile, group) in zip(tiles, groups)
        for activity in axes(runs, 2)
            runs[tile, activity] && push!(linked, (activity, group))
        end
    end
    links = sort!(collect(linked); by=reverse)
    return (;
        sources=String[source_names[a] for (a, _) in links],
        targets=String[target_names[g] for (_, g) in links],
        source_names,
        target_names,
    )
end
