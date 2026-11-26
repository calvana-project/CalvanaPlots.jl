# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# A run's values over time, for the Tiles a selection names, free of any plotting library.

"""
    _run_series(run, selection) -> @NamedTuple{times, values, groups, names}

Return the times, in s, of `run`'s start and of the end of each of its *Steps*, and the
temperatures, in K, of the *Tiles* `selection` names at those times, as a `Matrix{Float64}`
with one row per *Tile* and one column per time, with the group of each row and the name of
each group, as [`_tile_groups`](@ref) gives them. `run` is a `ChipRun`, which starts at time
0 and its initial temperature, or a record, which starts where its call began. The
temperatures are copied out of the run, one read per *Tile* and *Step*.

Throws `ArgumentError` for a *Tile* number the chip does not hold.
"""
function _run_series(run, selection)
    (; tiles, groups, names) = _tile_groups(_catalog(run), selection)
    start = _start(run)
    for tile in tiles
        1 <= tile <= length(start.temperatures) || throw(
            ArgumentError(
                "Tile $tile is not on this chip, which has " *
                "$(length(start.temperatures)) Tiles",
            ),
        )
    end
    values = [start.temperatures[tiles] Simulation.tile_temperatures(run)[tiles, :]]
    return (; times=[start.time; Simulation.times(run)], values, groups, names)
end

"""
    _catalog(run) -> Union{CompiledCatalog,Nothing}

Return the chip's catalog `run` holds: a `ChipRun`'s, and `nothing` for a record, which
holds none.
"""
_catalog(run::ChipRun) = run.catalog
_catalog(::AbstractSimulationRecord) = nothing

"""
    _start(run) -> @NamedTuple{time::Float64, temperatures::Vector{Float64}}

Return when `run` starts, in s, and every *Tile*'s temperature then, in K: a `ChipRun` at
time 0 and its initial temperature; a record where its call began, after the workload's
*Steps* before it, and the temperatures it started from.
"""
_start(run::ChipRun) = (; time=0.0, temperatures=run.initial_temperature)
function _start(record::SimulationRecord)
    return (; time=record.first_step * record.dt, temperatures=record.start)
end
