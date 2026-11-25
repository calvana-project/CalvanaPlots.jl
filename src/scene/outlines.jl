# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The outlines a 3D view of a chip draws on the Tiles' faces, free of any plotting library:
# the edges of each Tile, and the boundary of each group.

"""
    _outline(rects, owners, offset::Real)
        -> @NamedTuple{ends::Vector{NTuple{2,NTuple{2,Float64}}}, rects::Vector{Int}}

Return the outline of each owner's rectangles as straight pieces, each as its two ends `((x,
y), (x, y))`, with the position in `rects` of the rectangle it was cut from. `rects` holds
`west`, `south`, `east` and `north` sides; `owners` holds each rectangle's owner, such as
its *Tile* or its group, `0` for a rectangle with none, which gets no outline.

A side, or the part of one, that lies against another rectangle of the same owner is no part
of the outline, so the rectangles of one owner are outlined as one shape. With an `offset`,
the outline is drawn that far inside the shape: each piece moves `offset` into its
rectangle, and its ends are shortened at a convex corner and lengthened at a concave one, so
that the pieces still meet. `offset` must be less than half the shortest side of any
rectangle. The pieces come owner by owner, in increasing order.
"""
function _outline(rects::AbstractVector, owners::AbstractVector{<:Integer}, offset::Real)
    ends = NTuple{2,NTuple{2,Float64}}[]
    from = Int[]
    owned = Dict{Int,Vector{Int}}()
    for k in eachindex(rects)
        owners[k] == 0 || push!(get!(owned, owners[k], Int[]), k)
    end
    for owner in sort!(collect(keys(owned))), k in owned[owner]
        mine = owned[owner]
        rect = rects[k]
        for side in (:west, :south, :east, :north)
            vertical = side in (:west, :east)
            along = vertical ? (rect.south, rect.north) : (rect.west, rect.east)
            covered = NTuple{2,Float64}[]
            for other in mine
                other == k && continue
                _against(rect, rects[other], side) || continue
                theirs = if vertical
                    (rects[other].south, rects[other].north)
                else
                    (rects[other].west, rects[other].east)
                end
                push!(covered, (max(along[1], theirs[1]), min(along[2], theirs[2])))
            end
            for (low, high) in _uncovered(along, covered)
                if offset != 0
                    low -= offset * _corner_turn(rects, mine, rect, side, low, -1, offset)
                    high += offset * _corner_turn(rects, mine, rect, side, high, +1, offset)
                end
                push!(ends, _side_piece(rect, side, low, high, offset))
                push!(from, k)
            end
        end
    end
    return (; ends, rects=from)
end

"""
    _corner_turn(rects, mine, rect, side::Symbol, at::Real, direction::Int, offset::Real)
        -> Int

Return how the outline turns where a piece of `rect`'s `side` ends, at `at` along the side,
going in `direction` (`-1` towards the low end, `+1` towards the high end): `-1` at a convex
corner, `+1` at a concave one, `0` where the outline carries straight on. The shape is the
rectangles of `rects` at the positions in `mine`.
"""
function _corner_turn(
    rects, mine, rect, side::Symbol, at::Real, direction::Int, offset::Real
)
    # Just past the end, look on both sides of the line: the shape on the inner side means
    # the line carries on; on the outer side, the shape turns outwards across it, a concave
    # corner; on neither, the shape turns inwards, a convex corner. The step is half the
    # offset, well inside the shortest side, so no other corner is reached.
    step = offset / 2
    inside(x, y) = any(
        k -> rects[k].west < x < rects[k].east && rects[k].south < y < rects[k].north,
        mine,
    )
    line, inward = if side === :west
        (rect.west, +1)
    elseif side === :east
        (rect.east, -1)
    elseif side === :south
        (rect.south, +1)
    else
        (rect.north, -1)
    end
    past = at + direction * step
    probe(across) =
        side in (:west, :east) ? inside(line + across, past) : inside(past, line + across)
    probe(-inward * step) && return +1
    probe(inward * step) && return 0
    return -1
end

"""
    _uncovered(span::NTuple{2,Float64}, covered::AbstractVector{NTuple{2,Float64}})
        -> Vector{NTuple{2,Float64}}

Return the parts of `span` that no interval in `covered` covers, in order, each of non-zero
length.
"""
function _uncovered(span::NTuple{2,Float64}, covered::AbstractVector{NTuple{2,Float64}})
    pieces = NTuple{2,Float64}[]
    start = span[1]
    for (low, high) in sort(covered)
        low > start && push!(pieces, (start, low))
        start = max(start, high)
    end
    start < span[2] && push!(pieces, (start, span[2]))
    return pieces
end

"""
    _side_piece(rect, side::Symbol, low::Real, high::Real, offset::Real)
        -> NTuple{2,NTuple{2,Float64}}

Return the ends of the piece of `rect`'s `side` from `low` to `high` along it, moved
`offset` into the rectangle.
"""
function _side_piece(rect, side::Symbol, low::Real, high::Real, offset::Real)
    side === :west && return ((rect.west + offset, low), (rect.west + offset, high))
    side === :east && return ((rect.east - offset, low), (rect.east - offset, high))
    side === :south && return ((low, rect.south + offset), (high, rect.south + offset))
    return ((low, rect.north - offset), (high, rect.north - offset))
end
