# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# How Tiles are grouped, free of any plotting library: by the Node a given number of
# levels below the Root on their Leaf's path.

"""
    _deepest_level(stack::AbstractVector{LayerGeometry}) -> Int

Return the number of names in the longest *Leaf* path of `stack`, `0` where no *Tile* has
one.
"""
function _deepest_level(stack::AbstractVector{LayerGeometry})
    deepest = 0
    for geometry in stack, leaf in geometry.leaves
        leaf === nothing || (deepest = max(deepest, length(_path_names(leaf))))
    end
    return deepest
end

"""
    _path_names(path::AbstractString) -> Vector{SubString{String}}

Return the names in a *Leaf* path, from the *Root* down: `["GPU", "SM0"]` for `/GPU/SM0`.
"""
_path_names(path::AbstractString) = split(strip(path, '/'), '/'; keepempty=false)

"""
    _level_groups(stack::AbstractVector{LayerGeometry}, level::Int)
    _level_groups(leaves::AbstractVector, level::Int)
        -> @NamedTuple{groups::Vector{Int}, names::Vector{String}}

Group the *Tiles* of `stack`, or the *Tiles* whose *Leaf* paths are `leaves`, one per *Tile*
and `nothing` for one with none, by the *Node* `level` names below the *Root* on their
*Leaf*'s path: at level 1, every *Tile* under `/GPU` is one group. Return each *Tile*'s
group, `0` for a *Tile* with no *Leaf* or a *Leaf* above `level`, and each group's path, by
group number, numbered in the order of the *Tiles*.
"""
function _level_groups(stack::AbstractVector{LayerGeometry}, level::Int)
    return _level_groups(_tile_leaves(stack), level)
end
function _level_groups(leaves::AbstractVector, level::Int)
    groups = zeros(Int, length(leaves))
    names = String[]
    numbers = Dict{String,Int}()
    for (tile, leaf) in enumerate(leaves)
        leaf === nothing && continue
        path_names = _path_names(leaf)
        length(path_names) >= level || continue
        node = "/" * join(path_names[1:level], '/')
        groups[tile] = get!(numbers, node) do
            push!(names, node)
            return length(names)
        end
    end
    return (; groups, names)
end

"""
    _tile_leaves(stack::AbstractVector{LayerGeometry}) -> Vector{Union{String,Nothing}}

Return each *Tile*'s *Leaf* path in `stack`, by *Tile* number, `nothing` for one with none.
"""
function _tile_leaves(stack::AbstractVector{LayerGeometry})
    leaves = Vector{Union{String,Nothing}}(nothing, _tile_counts(stack).ntiles)
    for geometry in stack, (tile, leaf) in zip(geometry.tiles, geometry.leaves)
        leaves[tile] = leaf
    end
    return leaves
end

"""
    _splitting_level(stack::AbstractVector{LayerGeometry}) -> Int
    _splitting_level(leaves::AbstractVector) -> Int

Return the first level of the *Leaf* paths of `stack`, or of `leaves`, one per *Tile*, that
splits the *Tiles* into more than one group, as [`_level_groups`](@ref) groups them: `2`
where every *Tile* is under `/SoC` and `/SoC/GPU` and `/SoC/CPU` part them. Where no level
splits them, return the deepest, `0` where no *Tile* has a *Leaf*.
"""
function _splitting_level(stack::AbstractVector{LayerGeometry})
    return _splitting_level(_tile_leaves(stack))
end
function _splitting_level(leaves::AbstractVector)
    deepest = maximum(
        leaf -> leaf === nothing ? 0 : length(_path_names(leaf)), leaves; init=0
    )
    for level in 1:deepest
        length(_level_groups(leaves, level).names) > 1 && return level
    end
    return deepest
end
