# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The lines a 3D view draws between vertically coupled Tiles, free of any plotting library:
# where each is anchored, and where its ends lie once the stack is arranged.

"""
    _coupling_anchors(stack::AbstractVector{LayerGeometry}, couplings)
        -> Vector{@NamedTuple{lower::Int, upper::Int, lower_layer::Int, upper_layer::Int,
                              x::Float64, y::Float64}}

Return, for each pair `(lower, upper)` of *Tiles* in `couplings`, the two *Tiles*, the positions
of their *Layers* in `stack`, and the centre of the area they share, weighted by area. A pair
that shares no area is left out.

Throws `ArgumentError` naming the pair for a *Tile* that is not in `stack`.
"""
function _coupling_anchors(stack::AbstractVector{LayerGeometry}, couplings)
    rects = Dict{Int,Vector{AARect}}()
    layer_of = Dict{Int,Int}()
    for (code, geometry) in enumerate(stack),
        (rect, tile) in zip(geometry.rects, geometry.tiles)

        push!(get!(rects, tile, AARect[]), rect)
        layer_of[tile] = code
    end
    anchors = @NamedTuple{
        lower::Int, upper::Int, lower_layer::Int, upper_layer::Int, x::Float64, y::Float64
    }[]
    for (lower, upper) in couplings
        (haskey(rects, lower) && haskey(rects, upper)) || throw(
            ArgumentError(
                "coupling ($lower, $upper) names a Tile the stack does not hold; " *
                "expected two Tile numbers of the chip",
            ),
        )
        area, x, y = 0.0, 0.0, 0.0
        for below in rects[lower], above in rects[upper]
            west, east = max(below.west, above.west), min(below.east, above.east)
            south, north = max(below.south, above.south), min(below.north, above.north)
            (east > west && north > south) || continue
            shared = (east - west) * (north - south)
            area += shared
            x += shared * (west + east) / 2
            y += shared * (south + north) / 2
        end
        area > 0 || continue
        push!(
            anchors,
            (;
                lower,
                upper,
                lower_layer=layer_of[lower],
                upper_layer=layer_of[upper],
                x=x / area,
                y=y / area,
            ),
        )
    end
    return anchors
end

"""
    _coupling_lines(anchors, levels, shifts, drawn::AbstractVector{Bool}, selection)
        -> @NamedTuple{ends::Vector{NTuple{2,NTuple{3,Float64}}}, selected::Vector{Bool}}

Return the line of each anchor in `anchors` whose two *Layers* are drawn, as its two ends, and
whether it touches a *Tile* in `selection`. Each end lies on the face of its *Tile* that faces
the other *Tile*, the top of the lower and the bottom of the upper, or the reverse where the
stack is drawn upside down, moved in the plane by its *Tile*'s entry in `shifts`.

`levels` holds each *Layer*'s drawn `bottom` and `thickness`, and `drawn` whether each *Layer*
is drawn, both by position in the stack.
"""
function _coupling_lines(anchors, levels, shifts, drawn::AbstractVector{Bool}, selection)
    chosen = Set(selection)
    ends = NTuple{2,NTuple{3,Float64}}[]
    selected = Bool[]
    for anchor in anchors
        (drawn[anchor.lower_layer] && drawn[anchor.upper_layer]) || continue
        below, above = levels[anchor.lower_layer], levels[anchor.upper_layer]
        if below.bottom <= above.bottom
            z_lower, z_upper = below.bottom + below.thickness, above.bottom
        else
            z_lower, z_upper = below.bottom, above.bottom + above.thickness
        end
        (dx_lower, dy_lower) = shifts[anchor.lower]
        (dx_upper, dy_upper) = shifts[anchor.upper]
        push!(
            ends,
            (
                (anchor.x + dx_lower, anchor.y + dy_lower, z_lower),
                (anchor.x + dx_upper, anchor.y + dy_upper, z_upper),
            ),
        )
        push!(selected, anchor.lower in chosen || anchor.upper in chosen)
    end
    return (; ends, selected)
end
