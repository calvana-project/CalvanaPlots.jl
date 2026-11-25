# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# What colours a 3D view of a chip, free of any plotting library: one value per Tile, and the
# range the colours span.

"""
    _STANDARD_RANGES

The fixed colour range of each quantity a standard view knows, by the name `quantity` takes.
"""
const _STANDARD_RANGES = Dict{Symbol,Tuple{Float64,Float64}}(
    :temperature => (0.0, 120.0),  # in °C
)

"""
    _tile_counts(stack::AbstractVector{LayerGeometry})
        -> @NamedTuple{ntiles::Int, nstates::Int}

Return how many *Tiles* `stack` holds, and how many are states: those not on a *Layer* held at
a fixed temperature.
"""
function _tile_counts(stack::AbstractVector{LayerGeometry})
    ntiles = maximum(geometry -> maximum(geometry.tiles; init=0), stack; init=0)
    nstates = sum(
        geometry -> geometry.fixed ? 0 : length(unique(geometry.tiles)), stack; init=0
    )
    return (; ntiles, nstates)
end

"""
    _is_drawn(geometry::LayerGeometry, show_fixed::Bool, hidden) -> Bool

Return whether the *Layer* of `geometry` is drawn: unless its name is in `hidden`, or it is held
at a fixed temperature and `show_fixed` is not set.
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

"""
    _tile_values(values::AbstractVector{<:Real}, counts) -> Vector{Float64}

Return one value per *Tile* from `values`, which holds one per *Tile*, or one per state, as a
run's temperatures do; then each *Boundary Tile*, numbered after the states, gets `NaN`.
`counts` is what [`_tile_counts`](@ref) returns.

Throws `DimensionMismatch` for a vector of any other length.
"""
function _tile_values(values::AbstractVector{<:Real}, counts::NamedTuple)
    (; ntiles, nstates) = counts
    length(values) == ntiles && return Vector{Float64}(values)
    length(values) == nstates && return [values; fill(NaN, ntiles - nstates)]
    return throw(
        DimensionMismatch(
            "$(length(values)) values for a chip of $ntiles Tiles, $nstates of them states; " *
            "expected $ntiles values, one per Tile, or $nstates, one per state",
        ),
    )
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

Throws `ArgumentError`, listing the quantities known, for a `quantity` with no standard range.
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
    haskey(_STANDARD_RANGES, quantity) || throw(
        ArgumentError(
            "no standard colour range for quantity :$quantity; expected one of " *
            join((":$name" for name in sort!(collect(keys(_STANDARD_RANGES)))), ", "),
        ),
    )
    return _STANDARD_RANGES[quantity]
end
