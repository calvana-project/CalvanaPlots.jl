# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# One value per Tile at a moment of a run, free of any plotting library: what a map of a run
# colours. Power is read through the engine's own functions, a Step's inputs at a time, so
# that the run's Tiles × Steps power is never built.

"""
    _MAP_QUANTITIES

The names of the quantities a map reads from a run.
"""
const _MAP_QUANTITIES = (:temperature, :power, :power_density)

"""
    _map_values(run::ChipRun, chip::CompiledChip, quantity::Quantity, moment)
        -> Vector{Float64}

Return one value per *Tile* of `chip` at `moment` of `run`, in the engine's unit of
`quantity`: a temperature in K, a power in W, a power density in W/m². `moment` is `:peak`,
each *Tile*'s own largest value over the run's *Steps*; `:average`, each *Tile*'s mean over
them; `:last`, the last *Step*; or a *Step*'s number, from 1.

Throws `ArgumentError` for a `chip` the run was not built on, a `quantity` a map does not
read from a run, a `moment` not among these, and a run with no *Step*.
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
    _check_moment(moment, size(temperatures, 2))
    quantity.name === :temperature && return _moment_values(temperatures, moment)
    watts = _power_at(run, moment)
    quantity.name === :power && return watts
    return power_density(chip, watts)
end

"""
    _check_moment(moment, nsteps::Integer)

Throw `ArgumentError` for a `moment` that is not `:peak`, `:average`, `:last` or a *Step*'s
number from 1 to `nsteps`, and for a run of no *Step*, which has none.
"""
function _check_moment(moment, nsteps::Integer)
    nsteps > 0 || throw(ArgumentError("the run has no Step, so no moment to map"))
    moment isa Integer && !(moment isa Bool) && (1 <= moment <= nsteps) && return nothing
    moment in (:peak, :average, :last) && return nothing
    return throw(
        ArgumentError(
            "moment is $(repr(moment)); expected :peak, :average, :last or a Step's " *
            "number from 1 to $nsteps",
        ),
    )
end

"""
    _moment_values(values::AbstractMatrix, moment) -> Vector{Float64}

Return each row of `values`, one *Tile* × *Steps*, reduced to its value at `moment`.
"""
function _moment_values(values::AbstractMatrix, moment)
    moment === :peak && return vec(maximum(values; dims=2))
    moment === :average && return vec(sum(values; dims=2)) ./ size(values, 2)
    return Vector{Float64}(values[:, _step_of(moment, size(values, 2))])
end

"""
    _step_of(moment, nsteps::Integer) -> Int

Return the number of the *Step* `moment` names, `:last` or a number.
"""
_step_of(moment::Integer, ::Integer) = Int(moment)
_step_of(::Symbol, nsteps::Integer) = Int(nsteps)

"""
    _power_at(run::ChipRun, moment) -> Vector{Float64}

Return each *Tile*'s power at `moment` of `run`, in W, from its inputs' power through the
engine's `tile_power`: a *Step*'s inputs for `:last` and a number, the inputs' average for
`:average`, which gives each *Tile*'s average since a *Tile*'s power is a fixed weighting of
its inputs', and every *Step*'s in turn for `:peak`.
"""
function _power_at(run::ChipRun, moment)
    chip_power = run.simulator.chip_power
    dynamic, static = dynamic_power_per_step(run), static_power_per_step(run)
    nsteps = size(dynamic, 2)
    tile_watts(d, s) = tile_power(chip_power, d, s).total
    if moment === :average
        return tile_watts(
            vec(sum(dynamic; dims=2)) ./ nsteps, vec(sum(static; dims=2)) ./ nsteps
        )
    elseif moment === :peak
        peak = tile_watts(view(dynamic, :, 1), view(static, :, 1))
        for step in 2:nsteps
            peak .= max.(peak, tile_watts(view(dynamic, :, step), view(static, :, step)))
        end
        return peak
    end
    step = _step_of(moment, nsteps)
    return tile_watts(view(dynamic, :, step), view(static, :, step))
end
