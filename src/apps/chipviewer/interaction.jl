# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# What the viewer's controls mean, free of any plotting library: what a click selects,
# and how the inset slider is curved.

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
