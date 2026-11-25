# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# Where a 3D view of a chip draws each box, free of any plotting library: each Layer's drawn
# bottom and thickness, the inset that separates the Tiles, and the shift of each Tile when
# its group is exploded away from a centre.

"""
    _drawn_levels(stack::AbstractVector{LayerGeometry}, blend::Real, explode::Real)
        -> Vector{@NamedTuple{bottom::Float64, thickness::Float64}}

Return where each *Layer* of `stack` is drawn, in the same order: its bottom and its
thickness.

Each *Layer* is drawn `(1 - blend)` of the way at its own thickness and `blend` of the way
at the mean thickness of the stack, so `0` draws the true thicknesses and `1` draws them all
equal. A *Layer* resting on another, the one whose top face is at its bottom face, is drawn
on that *Layer*'s drawn top, `explode` above it; a *Layer* resting on none keeps its bottom.
"""
function _drawn_levels(stack::AbstractVector{LayerGeometry}, blend::Real, explode::Real)
    isempty(stack) && return @NamedTuple{bottom::Float64, thickness::Float64}[]
    mean = sum(geometry -> geometry.thickness, stack) / length(stack)
    thickness = [(1 - blend) * geometry.thickness + blend * mean for geometry in stack]
    bottom = [geometry.bottom for geometry in stack]
    # Two faces meet where their true heights agree to within rounding: the heights are sums
    # of thicknesses, so they carry the rounding of a few additions.
    atol = sqrt(eps(Float64)) * maximum(geometry -> geometry.thickness, stack)
    # Lowest true bottom first, so that the Layer a Layer rests on is placed before it.
    for k in sortperm(bottom)
        for support in eachindex(stack)
            top = stack[support].bottom + stack[support].thickness
            if support != k && isapprox(top, stack[k].bottom; atol)
                bottom[k] = bottom[support] + thickness[support] + explode
                break
            end
        end
    end
    return [(; bottom=bottom[k], thickness=thickness[k]) for k in eachindex(stack)]
end

"""
    _shortest_side(stack::AbstractVector{LayerGeometry}) -> Float64

Return the shortest side of any rectangle in `stack`, `0` for no rectangle.
"""
function _shortest_side(stack::AbstractVector{LayerGeometry})
    shortest = Inf
    for geometry in stack, rect in geometry.rects
        shortest = min(shortest, rect.east - rect.west, rect.north - rect.south)
    end
    return isfinite(shortest) ? shortest : 0.0
end

# 9/64 is 0.75² of a quarter: with a quarter of the shortest side as the largest inset, a
# slider at three quarters of its travel gave this, and anything beyond shrank the Tiles
# more than the view is served by.
"""
    _largest_inset(stack::AbstractVector{LayerGeometry}) -> Float64

Return the largest inset a 3D view applies to a *Tile*'s sides: 9/64 of the shortest side of
any rectangle in `stack`, so that the smallest keeps about 72% of its width.
"""
_largest_inset(stack::AbstractVector{LayerGeometry}) = 9 / 64 * _shortest_side(stack)

"""
    _touching_sides(geometry::LayerGeometry)
        -> Vector{@NamedTuple{west::Bool, south::Bool, east::Bool, north::Bool}}

Return, for each rectangle of `geometry`, which of its sides another rectangle of the same
*Tile* lies against. Only the rectangles of one *Tile* are compared, so a *Layer* of
single-rectangle *Tiles* costs one pass.
"""
function _touching_sides(geometry::LayerGeometry)
    (; rects, tiles) = geometry
    by_tile = Dict{Int,Vector{Int}}()
    for (k, tile) in enumerate(tiles)
        push!(get!(by_tile, tile, Int[]), k)
    end
    touching = fill((west=false, south=false, east=false, north=false), length(rects))
    for siblings in values(by_tile)
        length(siblings) == 1 && continue
        for k in siblings
            against(side) = any(j -> j != k && _against(rects[k], rects[j], side), siblings)
            touching[k] = (
                west=against(:west),
                south=against(:south),
                east=against(:east),
                north=against(:north),
            )
        end
    end
    return touching
end

"""
    _inset_rects(geometry::LayerGeometry, inset::Real, touching=_touching_sides(geometry))
        -> Vector{@NamedTuple{west::Float64, south::Float64, east::Float64, north::Float64}}

Return each rectangle of `geometry`, in the same order, with its sides moved `inset`
inwards, except a side that touches another rectangle of the same *Tile*, which stays: a
*Tile* of several rectangles shrinks as one. `touching` is what [`_touching_sides`](@ref)
returns, passed in where the same *Layer* is inset again and again.
"""
function _inset_rects(
    geometry::LayerGeometry, inset::Real, touching=_touching_sides(geometry)
)
    # A side stays where any rectangle of the same Tile lies against it. This keeps a gap
    # from opening inside the Tile; where only part of the side is shared, the rest of the
    # side stays too, which leaves a step in the outline rather than a gap.
    return map(geometry.rects, touching) do rect, sides
        return (;
            west=rect.west + (sides.west ? 0.0 : inset),
            south=rect.south + (sides.south ? 0.0 : inset),
            east=rect.east - (sides.east ? 0.0 : inset),
            north=rect.north - (sides.north ? 0.0 : inset),
        )
    end
end

"""
    _against(rect, other, side::Symbol) -> Bool

Return whether `other` lies against the `side` of `rect` (`:west`, `:south`, `:east` or
`:north`) along a stretch of non-zero length. Each holds `west`, `south`, `east` and `north`
sides, as an `AARect` does.
"""
function _against(rect, other, side::Symbol)
    overlap(low, high, other_low, other_high) = min(high, other_high) > max(low, other_low)
    side === :west && return other.east == rect.west &&
           overlap(rect.south, rect.north, other.south, other.north)
    side === :east && return other.west == rect.east &&
           overlap(rect.south, rect.north, other.south, other.north)
    side === :south && return other.north == rect.south &&
           overlap(rect.west, rect.east, other.west, other.east)
    return other.south == rect.north &&
           overlap(rect.west, rect.east, other.west, other.east)
end

"""
    _group_centres(stack::AbstractVector{LayerGeometry}, groups::AbstractVector{<:Integer})
        -> @NamedTuple{chip::NTuple{2,Float64}, groups::Dict{Int,NTuple{2,Float64}}}

Return the centre of the chip and of each group in `groups`, which holds one group number
per *Tile*, `0` for none: the centre of their rectangles, weighted by area. The chip's
counts only the *Layers* `drawn` marks, by position in `stack`, so that a hidden heatsink
does not pull it.

Throws `DimensionMismatch` if `groups` does not hold one number per *Tile*.
"""
function _group_centres(
    stack::AbstractVector{LayerGeometry},
    groups::AbstractVector{<:Integer};
    drawn::AbstractVector{Bool}=fill(true, length(stack)),
)
    (; ntiles) = _tile_counts(stack)
    length(groups) == ntiles || throw(
        DimensionMismatch(
            "$(length(groups)) group numbers for a chip of $ntiles Tiles; " *
            "expected one per Tile",
        ),
    )
    sums = Dict{Int,NTuple{3,Float64}}()  # group => (area, area × x, area × y)
    chip = (0.0, 0.0, 0.0)
    for (code, geometry) in enumerate(stack),
        (rect, tile) in zip(geometry.rects, geometry.tiles)

        area = (rect.east - rect.west) * (rect.north - rect.south)
        weighted = (
            area, area * (rect.west + rect.east) / 2, area * (rect.south + rect.north) / 2
        )
        drawn[code] && (chip = chip .+ weighted)
        group = groups[tile]
        group == 0 || (sums[group] = get(sums, group, (0.0, 0.0, 0.0)) .+ weighted)
    end
    middle((area, x, y)) = area > 0 ? (x / area, y / area) : (0.0, 0.0)
    return (; chip=middle(chip), groups=Dict(group => middle(sum) for (group, sum) in sums))
end

"""
    _group_shifts(stack, groups, radial, centre) -> Vector{NTuple{2,Float64}}

Return how far each *Tile* moves in the plane when its group is exploded: `radial` times the
distance from `centre` to the centre of the *Tile*'s group, so that a group moves as one and
keeps its shape.

`groups` holds each *Tile*'s group, one number per *Tile*, `0` for a *Tile* in no group,
which does not move. `centre` is a group, whose own *Tiles* stay where they are, or
`nothing` for the centre of the *Layers* `drawn` marks. Centres are those
[`_group_centres`](@ref) gives.

Throws `DimensionMismatch` if `groups` does not hold one number per *Tile*, and
`ArgumentError` for a `centre` that is no group in `groups`.
"""
function _group_shifts(
    stack::AbstractVector{LayerGeometry},
    groups::AbstractVector{<:Integer},
    radial::Real,
    centre::Union{Integer,Nothing};
    drawn::AbstractVector{Bool}=fill(true, length(stack)),
)
    centres = _group_centres(stack, groups; drawn)
    if centre === nothing
        origin = centres.chip
    else
        haskey(centres.groups, centre) || throw(
            ArgumentError(
                "explode centre $centre is no group; " *
                "expected one of the group numbers given",
            ),
        )
        origin = centres.groups[centre]
    end
    shift = Dict(
        group => radial .* (middle .- origin) for (group, middle) in centres.groups
    )
    return [group == 0 ? (0.0, 0.0) : shift[group] for group in groups]
end
