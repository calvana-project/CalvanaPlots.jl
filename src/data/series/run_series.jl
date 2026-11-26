# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# A run's values over time, for the Tiles a selection names, free of any plotting library.

"""
    _run_series(run, selection)
        -> @NamedTuple{times, values::Matrix{Float64}, groups::Vector{Int}, names::Vector{String}}

Return the time, in s, at the end of every *Step* of `run`, a `ChipRun` or a simulation
record, and the temperatures, in K, of the *Tiles* `selection` names, one row per *Tile*
and one column per *Step*, with the group of each row and the name of each group, as
[`_tile_groups`](@ref) gives them. The temperatures are copied out of the run, one read per
*Tile* and *Step*.
"""
function _run_series(run, selection)
    (; tiles, groups, names) = _tile_groups(_catalog(run), selection)
    values = Simulation.tile_temperatures(run)[tiles, :]
    return (; times=Simulation.times(run), values, groups, names)
end

"""
    _catalog(run) -> Union{CompiledCatalog,Nothing}

Return the chip's catalog `run` holds: a `ChipRun`'s, and `nothing` for a record, which
holds none.
"""
_catalog(run::ChipRun) = run.catalog
_catalog(::AbstractSimulationRecord) = nothing
