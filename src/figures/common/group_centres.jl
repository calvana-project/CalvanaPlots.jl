# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# Where a group of Tiles sits in the plane, free of any plotting library: what a figure names
# a group at, and moves it away from.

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
