# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# Which Layers and Tiles a 3D view draws, free of any plotting library: all but those
# hidden by name, and those held at a fixed temperature unless asked for.

"""
    _is_drawn(geometry::LayerGeometry, show_fixed::Bool, hidden) -> Bool

Return whether the *Layer* of `geometry` is drawn: unless its name is in `hidden`, or it is
held at a fixed temperature and `show_fixed` is not set.
"""
function _is_drawn(geometry::LayerGeometry, show_fixed::Bool, hidden)
    return (show_fixed || !geometry.fixed) && !(geometry.name in hidden)
end

"""
    _drawn_tiles(stack::AbstractVector{LayerGeometry}, show_fixed::Bool, hidden)
        -> Vector{Int}

Return the numbers of the *Tiles* drawn: those of every *Layer* [`_is_drawn`](@ref) keeps.
"""
function _drawn_tiles(stack::AbstractVector{LayerGeometry}, show_fixed::Bool, hidden)
    drawn = Int[]
    for geometry in stack
        _is_drawn(geometry, show_fixed, hidden) && append!(drawn, geometry.tiles)
    end
    return unique!(drawn)
end
