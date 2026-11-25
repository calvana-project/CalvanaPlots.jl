# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# What the viewer decides, free of any plotting library: how Tiles are grouped, what a click
# selects, how the inset slider is curved, and where the floor grid lies.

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
        -> @NamedTuple{groups::Vector{Int}, names::Vector{String}}

Group the *Tiles* of `stack` by the *Node* `level` names below the *Root* on their *Leaf*'s
path: at level 1, every *Tile* under `/GPU` is one group. Return each *Tile*'s group, `0`
for a *Tile* with no *Leaf* or a *Leaf* above `level`, and each group's path, by group
number, numbered in the order of the *Tiles*.
"""
function _level_groups(stack::AbstractVector{LayerGeometry}, level::Int)
    (; ntiles) = _tile_counts(stack)
    groups = zeros(Int, ntiles)
    names = String[]
    numbers = Dict{String,Int}()
    leaves = Vector{Union{String,Nothing}}(nothing, ntiles)
    for geometry in stack, (tile, leaf) in zip(geometry.tiles, geometry.leaves)
        leaves[tile] = leaf
    end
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
    _select(groups, tile) -> @NamedTuple{selection::Vector{Int}, centre::Union{Int,Nothing}}

Return what a click on `tile` selects, and what the radial explode then moves away from: the
*Tile*'s whole group, and that group, where `groups` gives it one; the *Tile* alone, and the
*Tile*, where there are no groups, since each *Tile* is then a group of its own; the *Tile*
alone, and the chip's centre, where the *Tile* is in no group; and nothing for a click on no
*Tile* (`tile` is `nothing`).
"""
function _select(
    groups::Union{AbstractVector{<:Integer},Nothing}, tile::Union{Integer,Nothing}
)
    tile === nothing && return (; selection=Int[], centre=nothing)
    groups === nothing && return (; selection=[Int(tile)], centre=Int(tile))
    groups[tile] == 0 && return (; selection=[Int(tile)], centre=nothing)
    group = Int(groups[tile])
    return (; selection=findall(==(group), groups), centre=group)
end

"""
    _inset_fraction(position::Real) -> Float64

Return the fraction of the largest inset a slider at `position`, from 0 to 1, asks for: its
square, so that the small insets, the ones most used, get most of the slider's travel.
"""
_inset_fraction(position::Real) = Float64(position)^2

"""
    _nice_step(span::Real, count::Integer) -> Float64

Return the step of a grid that cuts `span` into about `count` cells: the smallest of 1, 2 or
5 times a power of ten that is at least `span / count`.
"""
function _nice_step(span::Real, count::Integer)
    rough = span / count
    rough > 0 || return 1.0
    power = 10.0^floor(log10(rough))
    for factor in (1, 2, 5, 10)
        factor * power >= rough && return factor * power
    end
    return 10 * power
end

"""
    _floor_grid(stack::AbstractVector{LayerGeometry}, z::Real)
        -> Vector{NTuple{2,NTuple{3,Float64}}}

Return the lines of a square-celled grid at height `z`, under the whole of `stack`, as their
two ends: it covers every rectangle with a margin of a fifth of the larger side, in about
ten cells along it, its lines on multiples of a round step.
"""
function _floor_grid(stack::AbstractVector{LayerGeometry}, z::Real)
    west, south, east, north = Inf, Inf, -Inf, -Inf
    for geometry in stack, rect in geometry.rects
        west, south = min(west, rect.west), min(south, rect.south)
        east, north = max(east, rect.east), max(north, rect.north)
    end
    isfinite(west) || return NTuple{2,NTuple{3,Float64}}[]
    side = max(east - west, north - south)
    margin = side / 5
    step = _nice_step(side + 2 * margin, 10)
    xs = (floor((west - margin) / step) * step):step:(ceil((east + margin) / step) * step)
    ys = (floor((south - margin) / step) * step):step:(ceil((north + margin) / step) * step)
    lines = NTuple{2,NTuple{3,Float64}}[]
    for x in xs
        push!(lines, ((x, first(ys), z), (x, last(ys), z)))
    end
    for y in ys
        push!(lines, ((first(xs), y, z), (last(xs), y, z)))
    end
    return lines
end
