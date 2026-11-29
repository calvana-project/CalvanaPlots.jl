# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# Each group's values over time reduced to one, free of any plotting library: what a group's
# line draws. A run's values are read a Step at a time, so that nothing of the run's
# Tiles × Steps size is built.

"""
    _reduced_series(column, nsteps::Integer, members, reduction, band::Bool)
        -> @NamedTuple{values::Matrix{Float64}, low, high}

Return, for each group of `members`, a vector of the *Tiles* or series it holds, its values
at each of `nsteps` *Steps* reduced to one by `reduction`, as a matrix of one row per group
and one column per *Step*; and where `band` is set, each group's lowest and highest value at
each *Step*, in matrices of the same shape, `nothing` otherwise. `column(step)` returns every
value at a *Step*, indexed by the numbers `members` holds. A group holding nothing is `NaN`
throughout, a gap in its line.

`reduction` is given a copy of a group's values, made into one buffer for each group, so
that a reduction that changes its argument, such as `sort!`, leaves the values it was given
as they were.
"""
function _reduced_series(column, nsteps::Integer, members, reduction, band::Bool)
    values = Matrix{Float64}(undef, length(members), nsteps)
    low = band ? similar(values) : nothing
    high = band ? similar(values) : nothing
    buffers = [Vector{Float64}(undef, length(numbers)) for numbers in members]
    for step in 1:nsteps
        at_step = column(step)
        for (group, numbers) in enumerate(members)
            if isempty(numbers)
                values[group, step] = NaN
                if low !== nothing && high !== nothing
                    low[group, step] = high[group, step] = NaN
                end
                continue
            end
            buffer = copyto!(buffers[group], view(at_step, numbers))
            if low !== nothing && high !== nothing
                low[group, step], high[group, step] = extrema(buffer)
            end
            values[group, step] = reduction(buffer)
        end
    end
    return (; values, low, high)
end

"""
    _group_reduction(quantity, reduction, band) -> @NamedTuple{reduction, band::Bool}

Return the reduction and whether a band is drawn: those given, or, left out, the quantity's
default reduction, and a band unless the quantity is additive and no reduction is given.
"""
function _group_reduction(quantity, reduction, band)
    given = reduction !== nothing
    additive = quantity !== nothing && quantity.additive
    return (;
        reduction=something(reduction, _default_reduction(quantity)),
        band=something(band, !(additive && !given)),
    )
end

"""
    _band_points(times, low, high, quantity, factor::Real, columns::Integer)
        -> @NamedTuple{x::Vector{Float64}, low::Vector{Float64}, high::Vector{Float64}}

Return a band's points from its lowest and highest values at `times`, in s, in the engine's
unit: its times divided by `factor`, the time unit's, and its values in the unit `quantity`
is shown in; a long band downsampled to `columns` pixel columns, keeping the points M4 keeps
of either edge, so that no extreme of either is lost.
"""
function _band_points(times, low, high, quantity, factor::Real, columns::Integer)
    low = _to_shown_unit!(Vector{Float64}(low), quantity)
    high = _to_shown_unit!(Vector{Float64}(high), quantity)
    kept = sort!(union(_m4_indices(times, low, columns), _m4_indices(times, high, columns)))
    return (; x=Float64.(times[kept]) ./ factor, low=low[kept], high=high[kept])
end

"""
    _series_members(groups, nseries::Integer) -> Vector{Vector{Int}}

Return the series of each group, by group number, from `groups`, one group number per
series from 1; left out, `nothing`, each series is a group of its own.
"""
_series_members(::Nothing, nseries::Integer) = [[series] for series in 1:nseries]
function _series_members(groups::AbstractVector{<:Integer}, ::Integer)
    members = [Int[] for _ in 1:maximum(groups; init=0)]
    for (series, group) in enumerate(groups)
        push!(members[group], series)
    end
    return members
end

"""
    _run_groups(run::ChipRun, selection)
        -> @NamedTuple{members::Vector{Vector{Int}}, names::Vector{String}}

Return the *Tiles* of each group of `run`'s chip, by group number, and each group's name:
the groups `selection` names, as [`_tile_groups`](@ref) gives them; or, where `selection` is
`nothing`, the *Nodes* of the first level of the *Leaf* paths that parts the chip, named by
their last name, `GPU` for `/SoC/GPU`, every *Layer*'s *Tiles* with them; none, with a
warning, where no *Tile* has a *Leaf*.

Throws `ArgumentError` for a *Tile* number the chip does not hold.
"""
function _run_groups(run::ChipRun, selection)
    ntiles = length(run.initial_temperature)
    if selection === nothing
        leaves = map(1:ntiles) do tile
            path = leafpath(run.catalog, tile)
            return path === nothing ? nothing : string(path)
        end
        (; groups, names) = _level_groups(leaves, _splitting_level(leaves))
        isempty(names) &&
            @warn "no Tile of this chip has a Leaf, so there are no groups to draw; " *
                "give a selection, such as Tile numbers"
        members = [findall(==(group), groups) for group in eachindex(names)]
        return (; members, names=[String(last(_path_names(name))) for name in names])
    end
    (; tiles, groups, names) = _tile_groups(run.catalog, selection)
    _check_tile_numbers(tiles, ntiles)
    members = [Int[] for _ in names]
    for (tile, group) in zip(tiles, groups)
        push!(members[group], tile)
    end
    return (; members, names)
end

"""
    _run_group_series(run::ChipRun, members, quantity::Quantity, reduction, band::Bool)
        -> @NamedTuple{times::Vector{Float64}, values, low, high}

Return the times, in s, and each group's `quantity` reduced as
[`_reduced_series`](@ref) reduces it, in the engine's unit: a temperature from the run's
start, time 0 and its initial temperature, then at the end of each *Step*; a power at the end
of each *Step*, each *Step*'s inputs through the engine's `tile_power`.

Throws `ArgumentError` for a `quantity` that is neither a temperature nor a power.
"""
function _run_group_series(run::ChipRun, members, quantity::Quantity, reduction, band::Bool)
    if quantity.name === :temperature
        temperatures = tile_temperatures(run)
        column =
            step -> step == 1 ? run.initial_temperature : view(temperatures, :, step - 1)
        series = _reduced_series(
            column, size(temperatures, 2) + 1, members, reduction, band
        )
        return (; times=[0.0; collect(Simulation.times(run))], series...)
    elseif quantity.name === :power
        chip_power = run.simulator.chip_power
        dynamic, static = dynamic_power_per_step(run), static_power_per_step(run)
        watts =
            step ->
                tile_power(chip_power, view(dynamic, :, step), view(static, :, step)).total
        series = _reduced_series(watts, size(dynamic, 2), members, reduction, band)
        return (; times=collect(Simulation.times(run)), series...)
    end
    return throw(
        ArgumentError(
            "a group's line reads temperature and power from a run, not $(quantity.name); " *
            "give other values as times and a matrix",
        ),
    )
end
