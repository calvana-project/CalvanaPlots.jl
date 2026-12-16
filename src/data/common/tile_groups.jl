# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The groups a caller's selection of Tiles makes, free of any plotting library: a figure
# colours and names what was asked for together as one.

"""
    _tile_groups(catalog, selection)
        -> @NamedTuple{tiles::Vector{Int}, groups::Vector{Int}, names::Vector{String}}

Return the *Tiles* `selection` names, the group of each, and each group's name, by group
number:

- a *Tile*'s number is a group of one, named as `Catalog.describe` names it,
  `/CORE on DIE (Tile 5)`, or `Tile 5` where `catalog` is `nothing`;
- a path such as `"/GPU/SM0"`, or a domain, is a group of the *Tiles* `Catalog.tiles` gives
  it, named by it: `/GPU/SM0`, `VC_IO`;
- a vector of these is one group for each, numbered in its order. A *Tile* named by two of
  them is listed in each.

`catalog` is the chip's `CompiledCatalog`, or `nothing` where there is none, as for a
record; then only *Tile* numbers can be named.

Throws `ArgumentError` for an empty selection, and for a path or domain with no catalog to
find it in; `Catalog.tiles` throws for one the chip does not hold.
"""
function _tile_groups(catalog, selection::AbstractVector)
    isempty(selection) && throw(
        ArgumentError(
            "the selection is empty; " *
            "expected a Tile, a path or a domain, or a vector of them",
        ),
    )
    tiles, groups, names = Int[], Int[], String[]
    for (group, item) in enumerate(selection)
        found = _group_tiles(catalog, item)
        append!(tiles, found)
        append!(groups, Iterators.repeated(group, length(found)))
        push!(names, _group_name(catalog, item))
    end
    return (; tiles, groups, names)
end
_tile_groups(catalog, selection) = _tile_groups(catalog, [selection])

"""
    _group_tiles(catalog, item) -> Vector{Int}

Return the *Tiles* one item of a selection names: a *Tile*'s number alone, or what
`Catalog.tiles` gives a path or a domain. Throws `ArgumentError` for a path or domain where
`catalog` is `nothing`.
"""
_group_tiles(catalog, tile::Integer) = [Int(tile)]
function _group_tiles(catalog, item)
    catalog === nothing && throw(
        ArgumentError(
            "$(repr(item)) names Tiles by path or domain, " *
            "which needs the chip's catalog; " *
            "pass the run, which holds it, or Tile numbers",
        ),
    )
    return Catalog.tiles(catalog, item)
end

"""
    _group_name(catalog, item) -> String

Return the name the legend gives the group of one item of a selection: for a *Tile*, its
*Leaf*, its *Layer* and its number, as `Catalog.describe` writes them, `/CORE on DIE
(Tile 5)`, or `Tile 5` where `catalog` is `nothing` or holds no such *Tile*; the path as
written; or the domain's name.
"""
_group_name(catalog, tile::Integer) = describe(catalog, tile)
_group_name(catalog, name::AbstractTypedSymbol) = string(name.name)
_group_name(catalog, item) = string(item)

"""
    _check_tile_numbers(tiles, ntiles::Integer)

Throw `ArgumentError` for a *Tile* number in `tiles` that a chip of `ntiles` *Tiles* does not
hold, naming it and the chip's count.
"""
function _check_tile_numbers(tiles, ntiles::Integer)
    for tile in tiles
        1 <= tile <= ntiles ||
            throw(ArgumentError("Tile $tile is not on this chip, which has $ntiles Tiles"))
    end
    return nothing
end
