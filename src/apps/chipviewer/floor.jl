# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The grid the viewer lays under the stack, free of any plotting library.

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
