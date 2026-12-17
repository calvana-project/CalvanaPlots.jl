# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The values a figure gives each Tile, free of any plotting library: how many Tiles
# and states a stack holds, and one value per Tile from a vector per Tile or per state.

"""
    _tile_counts(stack::AbstractVector{LayerGeometry})
        -> @NamedTuple{ntiles::Int, nstates::Int}

Return how many *Tiles* `stack` holds, and how many are states: those not on a *Layer* held
at a fixed temperature.
"""
function _tile_counts(stack::AbstractVector{LayerGeometry})
    ntiles = maximum(geometry -> maximum(geometry.tiles; init=0), stack; init=0)
    nstates = sum(
        geometry -> geometry.fixed ? 0 : length(unique(geometry.tiles)), stack; init=0
    )
    return (; ntiles, nstates)
end

"""
    _tile_values(values::AbstractVector{<:Real}, counts) -> Vector{Float64}

Return one value per *Tile* from `values`, which holds one per *Tile*, or one per state, as
a run's temperatures do; then each *Boundary Tile*, numbered after the states, gets `NaN`.
A value that is not finite becomes `NaN`, no value. `counts` is what [`_tile_counts`](@ref)
returns.

Throws `DimensionMismatch` for a vector of any other length.
"""
function _tile_values(values::AbstractVector{<:Real}, counts::NamedTuple)
    (; ntiles, nstates) = counts
    # An infinite value is no value: drawn, it would take the colour at an end of the range.
    finite(value) = isfinite(value) ? Float64(value) : NaN
    length(values) == ntiles && return Float64[finite(value) for value in values]
    length(values) == nstates &&
        return [Float64[finite(value) for value in values]; fill(NaN, ntiles - nstates)]
    return throw(
        DimensionMismatch(
            "$(length(values)) values for a chip of $ntiles Tiles, " *
            "$nstates of them states; " *
            "expected $ntiles values, one per Tile, or $nstates, one per state",
        ),
    )
end
