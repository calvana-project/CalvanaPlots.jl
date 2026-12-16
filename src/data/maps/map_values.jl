# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# One value per Tile at a moment of a run, free of any plotting library: what a map of a run
# colours. The moments are the words every figure shares, in `data/common/moments.jl`. Power
# is read through the engine's own functions, a Step's inputs at a time, so that the run's
# Tiles × Steps power is never built.

"""
    _MAP_QUANTITIES

The names of the quantities a map reads from a run.
"""
const _MAP_QUANTITIES = (:temperature, :power, :power_density)

"""
    _map_values(run::ChipRun, chip::CompiledChip, quantity::Quantity, moment)
        -> Vector{Float64}

Return one value per *Tile* of `chip` at `moment` of `run`, in the engine's unit of
`quantity`: a temperature in K, a power in W, a power density in W/m². `moment` is one of
[`_MOMENTS`](@ref) or a *Step*'s number, from 1; at `:total_peak`, every *Tile* at the
*Step* where the chip's total power is largest, for a power or a power density.

# Errors

`ArgumentError` for a `chip` the run was not built on, a `quantity` a map does not read
from a run, and what [`_check_moment`](@ref) refuses of `moment`.
"""
function _map_values(run::ChipRun, chip::CompiledChip, quantity::Quantity, moment)
    run.simulator.discrete.chip === chip || throw(
        ArgumentError(
            "the chip given is not the one the run was built on; give the CompiledChip " *
            "the run's models were built from",
        ),
    )
    quantity.name in _MAP_QUANTITIES || throw(
        ArgumentError(
            "a map reads $(join(_MAP_QUANTITIES, ", ", " and ")) from a run, not " *
            "$(quantity.name); give other values with `color` and their `quantity`",
        ),
    )
    temperatures = tile_temperatures(run)
    # A map's total is the chip's power, for a power density as for a power: its Tiles'
    # densities do not add up, but the Step of the largest total power is still one Step.
    _check_moment(
        moment, size(temperatures, 2), quantity.name === :temperature ? quantity : POWER
    )
    quantity.name === :temperature && return _moment_values(temperatures, moment)
    watts = _power_at(run, moment)
    quantity.name === :power && return watts
    return power_density(chip, watts)
end

"""
    _power_at(run::ChipRun, moment) -> Vector{Float64}

Return each *Tile*'s power at `moment` of `run`, in W, from its inputs' power through the
engine's `tile_power`, one *Step* at a time, so that the run's *Tiles* × *Steps* power is
never built; for `:average`, from the inputs' average, a single call.
"""
function _power_at(run::ChipRun, moment)
    chip_power = run.simulator.chip_power
    dynamic, static = dynamic_power_per_step(run), static_power_per_step(run)
    nsteps = size(dynamic, 2)
    tile_watts(d, s) = tile_power(chip_power, d, s).total
    # A Tile's power is a fixed weighting of its inputs', so the inputs' average gives each
    # Tile's average in one call where every Step's would take one each.
    if moment === :average
        return tile_watts(
            vec(sum(dynamic; dims=2)) ./ nsteps, vec(sum(static; dims=2)) ./ nsteps
        )
    end
    at_step(step) = tile_watts(view(dynamic, :, step), view(static, :, step))
    return _moment_values(at_step, nsteps, moment)
end
