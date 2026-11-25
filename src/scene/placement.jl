# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# Where a 3D view of a chip draws each box, free of any plotting library: each Layer's drawn
# bottom and thickness, the inset that separates the Tiles, and the shift of each Tile when
# its group is exploded away from a centre.

"""
    _drawn_levels(stack::AbstractVector{LayerGeometry}, blend::Real, explode::Real)
        -> Vector{@NamedTuple{bottom::Float64, thickness::Float64}}

Return where each *Layer* of `stack` is drawn, in the same order: its bottom and its thickness.

Each *Layer* is drawn `(1 - blend)` of the way at its own thickness and `blend` of the way at
the mean thickness of the stack, so `0` draws the true thicknesses and `1` draws them all
equal. A *Layer* resting on another, the one whose top face is at its bottom face, is drawn on
that *Layer*'s drawn top, `explode` above it; a *Layer* resting on none keeps its bottom.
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
    _largest_inset(stack::AbstractVector{LayerGeometry}) -> Float64

Return the largest inset a 3D view applies to a *Tile*'s sides: a quarter of the shortest side
of any rectangle in `stack`, so that the smallest keeps half its width. `0` for no rectangle.
"""
function _largest_inset(stack::AbstractVector{LayerGeometry})
    shortest = Inf
    for geometry in stack, rect in geometry.rects
        shortest = min(shortest, rect.east - rect.west, rect.north - rect.south)
    end
    return isfinite(shortest) ? shortest / 4 : 0.0
end

"""
    _inset_rects(geometry::LayerGeometry, inset::Real)
        -> Vector{@NamedTuple{west::Float64, south::Float64, east::Float64, north::Float64}}

Return each rectangle of `geometry`, in the same order, with its sides moved `inset` inwards,
except a side that touches another rectangle of the same *Tile*, which stays: a *Tile* of
several rectangles shrinks as one.
"""
function _inset_rects(geometry::LayerGeometry, inset::Real)
    (; rects, tiles) = geometry
    return map(eachindex(rects)) do k
        rect = rects[k]
        # A side stays where any rectangle of the same Tile lies against it. This keeps a gap
        # from opening inside the Tile; where only part of the side is shared, the rest of
        # the side stays too, which leaves a step in the outline rather than a gap.
        function touches(side)
            any(eachindex(rects)) do other
                return other != k &&
                       tiles[other] == tiles[k] &&
                       _against(rect, rects[other], side)
            end
        end
        return (;
            west=rect.west + (touches(:west) ? 0.0 : inset),
            south=rect.south + (touches(:south) ? 0.0 : inset),
            east=rect.east - (touches(:east) ? 0.0 : inset),
            north=rect.north - (touches(:north) ? 0.0 : inset),
        )
    end
end

"""
    _against(rect::AARect, other::AARect, side::Symbol) -> Bool

Return whether `other` lies against the `side` of `rect` (`:west`, `:south`, `:east` or
`:north`) along a stretch of non-zero length.
"""
function _against(rect::AARect, other::AARect, side::Symbol)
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
    _group_shifts(stack, groups, radial, centre) -> Vector{NTuple{2,Float64}}

Return how far each *Tile* moves in the plane when its group is exploded: `radial` times the
distance from `centre` to the centre of the *Tile*'s group, so that a group moves as one and
keeps its shape.

`groups` holds each *Tile*'s group, one number per *Tile*, `0` for a *Tile* in no group, which
does not move. `centre` is a group, whose own *Tiles* stay where they are, or `nothing` for the
centre of the whole chip. A group's centre, and the chip's, is the centre of its rectangles,
weighted by area.

Throws `DimensionMismatch` if `groups` does not hold one number per *Tile*, and
`ArgumentError` for a `centre` that is no group in `groups`.
"""
function _group_shifts(
    stack::AbstractVector{LayerGeometry},
    groups::AbstractVector{<:Integer},
    radial::Real,
    centre::Union{Integer,Nothing},
)
    (; ntiles) = _tile_counts(stack)
    length(groups) == ntiles || throw(
        DimensionMismatch(
            "$(length(groups)) group numbers for a chip of $ntiles Tiles; expected one per Tile",
        ),
    )
    sums = Dict{Int,NTuple{3,Float64}}()  # group => (area, area × x, area × y)
    chip = (0.0, 0.0, 0.0)
    for geometry in stack, (rect, tile) in zip(geometry.rects, geometry.tiles)
        area = (rect.east - rect.west) * (rect.north - rect.south)
        weighted = (
            area, area * (rect.west + rect.east) / 2, area * (rect.south + rect.north) / 2
        )
        chip = chip .+ weighted
        group = groups[tile]
        group == 0 || (sums[group] = get(sums, group, (0.0, 0.0, 0.0)) .+ weighted)
    end
    middle((area, x, y)) = area > 0 ? (x / area, y / area) : (0.0, 0.0)
    if centre === nothing
        origin = middle(chip)
    else
        haskey(sums, centre) || throw(
            ArgumentError(
                "explode centre $centre is no group; expected one of the group numbers given",
            ),
        )
        origin = middle(sums[centre])
    end
    shift = Dict(group => radial .* (middle(sum) .- origin) for (group, sum) in sums)
    return [groups[tile] == 0 ? (0.0, 0.0) : shift[groups[tile]] for tile in 1:ntiles]
end
