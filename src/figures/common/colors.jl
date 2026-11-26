# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# How a figure colours its Tiles by value, free of any plotting library: the check of
# the colour given, and the range the colours span.

"""
    _check_color(color)

Throw `ArgumentError` for a `color` that is a vector of anything but numbers: a vector
colours by value, one colour is given alone.
"""
function _check_color(color)
    color isa AbstractVector &&
        !(eltype(color) <: Real) &&
        throw(
            ArgumentError(
                "color is a vector of $(eltype(color)); expected numbers, " *
                "one per Tile or one per state, or a single colour",
            ),
        )
    return nothing
end

"""
    _color_range(values, drawn, colorrange, quantity, relative) -> Tuple{Float64,Float64}

Return the range the colours of `values` span, the first that applies of:

- `colorrange`, where it is not `nothing`;
- the range of the finite values of the *Tiles* in `drawn`, where `relative` is set or
  `quantity` is `nothing`;
- the standard range of `quantity`.

A relative range with no finite value is `(0, 1)`, and one of a single value `v` is
`(v, v + 1)`, so that every *Tile* takes the colour at the low end.

Throws `ArgumentError`, listing the quantities known, for a `quantity` with no standard
range.
"""
function _color_range(
    values::AbstractVector{Float64},
    drawn::AbstractVector{Int},
    colorrange,
    quantity::Union{Symbol,Nothing},
    relative::Bool,
)
    colorrange === nothing || return (Float64(colorrange[1]), Float64(colorrange[2]))
    if relative || quantity === nothing
        low, high = Inf, -Inf
        for tile in drawn
            value = values[tile]
            isfinite(value) || continue
            low, high = min(low, value), max(high, value)
        end
        low > high && return (0.0, 1.0)
        return low == high ? (low, low + 1) : (low, high)
    end
    _check_quantity(quantity)
    return _STANDARD_RANGES[quantity]
end
