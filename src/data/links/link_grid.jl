# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# Which sources link to which targets, free of any plotting library: the grid a matrix of
# links draws, and the links a compiled chip declares, from each Activity to what runs it.

"""
    _link_grid(sources, targets, source_names, target_names)
        -> @NamedTuple{columns::Vector{String}, rows::Vector{String},
                       links::Vector{Tuple{Int,Int}}, unlisted_columns::Vector{Int},
                       unlisted_rows::Vector{Int}}

Return the grid of the links from `sources[k]` to `targets[k]`, one link per entry: the
sources as columns and the targets as rows, each named once, and each link once, as its
column and its row, sorted by row and then by column.

The columns are `source_names` and the rows `target_names`, in their order, which may name
some that no link has; `nothing` gives the names the links have, in the order they first
appear. A name given twice is kept once, at its first place, with a warning. A link naming a
source or a target the names given leave out adds it after them, with a warning, since the
names given are likely missing it; `unlisted_columns` and `unlisted_rows` hold the numbers of
those added. Names are compared as [`_link_name`](@ref) writes them.

# Errors

- `DimensionMismatch` for `targets` with not one per source.
- `ArgumentError` for `source_names` or `target_names` given as one string, which would
  otherwise be read as a name per character.
"""
function _link_grid(sources, targets, source_names, target_names)
    length(targets) == length(sources) || throw(
        DimensionMismatch(
            "$(length(targets)) targets for $(length(sources)) sources; expected one of " *
            "each per link",
        ),
    )
    from = String[_link_name(source) for source in sources]
    to = String[_link_name(target) for target in targets]
    (columns, unlisted_columns) = _link_names(from, source_names, "source")
    (rows, unlisted_rows) = _link_names(to, target_names, "target")
    column = Dict(name => k for (k, name) in enumerate(columns))
    row = Dict(name => k for (k, name) in enumerate(rows))
    links = sort!(unique!([(column[a], row[b]) for (a, b) in zip(from, to)]); by=reverse)
    return (; columns, rows, links, unlisted_columns, unlisted_rows)
end

"""
    _link_names(found::Vector{String}, given, kind::AbstractString)
        -> Tuple{Vector{String},Vector{Int}}

Return the names of one side of a grid, and the numbers of those `given` leaves out: `given`,
each once, followed by any name of `found` it leaves out, with a warning for each name given
twice and one naming those left out; or where `given` is `nothing`, the names of `found` in
the order they first appear, none left out. `kind` says which side, `source` or `target`.
Throws `ArgumentError` for `given` that is one string.
"""
function _link_names(found::Vector{String}, given, kind::AbstractString)
    given === nothing && return (unique(found), Int[])
    given isa AbstractString && throw(
        ArgumentError(
            "$(kind)_names is $(repr(given)), a single name; expected one name per " *
            "$kind, such as [$(repr(given))]",
        ),
    )
    written = String[_link_name(name) for name in given]
    names = unique(written)
    twice = unique!([name for name in written if count(==(name), written) > 1])
    isempty(twice) || @warn "the $kind names give $(join(repr.(twice), ", ")) more " *
        "than once; each is drawn once, at its first place"
    missing_names = setdiff(unique(found), names)
    isempty(missing_names) || @warn "a link names the $(kind)s " *
        "$(join(repr.(missing_names), ", ")), which the $(kind) names given leave out; " *
        "they are drawn after them, marked as not listed"
    unlisted = collect((length(names) + 1):(length(names) + length(missing_names)))
    return (append!(names, missing_names), unlisted)
end

"""
    _link_name(name) -> String

Return how a matrix of links writes and compares `name`: a typed symbol, such as an
*Activity*'s name, by the name it wraps, `COMPUTE`; anything else as `string` writes it.
"""
_link_name(name::AbstractTypedSymbol) = string(name.name)
_link_name(name) = string(name)

"""
    _chip_links(chip::CompiledChip, catalog::CompiledCatalog, selection)
        -> @NamedTuple{sources::Vector{String}, targets::Vector{String},
                       source_names::Vector{String}, target_names::Vector{String}}

Return the links a compiled chip declares, from each *Activity* to each target where some
*Tile* runs it: one entry per link, every declared *Activity* among `source_names`, in the
order the vocabulary codes them, whether or not a target runs it. The targets are each
*Leaf*, in the order compile numbers their *Tiles*, where `selection` is `nothing`: the
order of the tree, except that a *Leaf* whose *Tiles* are all on a *Layer* held at a fixed
temperature comes after the others, since compile numbers those *Tiles* last. Otherwise the
targets are the groups of
`selection`, as [`_tile_groups`](@ref) takes it, in its order, a group linked to every
*Activity* one of its *Tiles* runs.
"""
function _chip_links(chip::CompiledChip, catalog::CompiledCatalog, selection)
    source_names = String[string(name) for name in declared_symbols(catalog, ActivityName)]
    if selection === nothing
        # A Leaf's first Tile gives its place. Compile numbers the Tiles of finite capacity
        # first, each Leaf's in the order of the tree, then those of infinite capacity, so
        # the order is the tree's but for a Leaf only on a held Layer. The engine has no
        # public list of the Leaves in the tree's order to read instead.
        leaves = [leafpath(catalog, tile) for tile in 1:ntiles(chip)]
        tiles = findall(!isnothing, leaves)
        target_names = unique(String[string(leaves[tile]) for tile in tiles])
        groups = indexin(String[string(leaves[tile]) for tile in tiles], target_names)
    else
        (; tiles, groups, names) = _tile_groups(catalog, selection)
        _check_tile_numbers(tiles, ntiles(chip))
        target_names = names
    end
    # The Tiles that run each Activity, a column of the map, which `findall` reads by its
    # stored entries only.
    runs = activity_map(chip)
    members = Dict{Int,Vector{Int}}()
    for (tile, group) in zip(tiles, groups)
        push!(get!(members, tile, Int[]), group)
    end
    linked = Set{Tuple{Int,Int}}()
    for activity in axes(runs, 2), tile in findall(runs[:, activity])
        for group in get(members, tile, Int[])
            push!(linked, (activity, group))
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
