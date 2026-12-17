# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# What a chart of lanes draws, free of any plotting library: the intervals a state sampled
# at every Step is cut into, a run's excursions over its limits as lanes with their totals,
# and a value behind the lanes reduced to the columns.

"""
    _state_intervals(edges::AbstractVector, states::AbstractMatrix)
        -> @NamedTuple{lane::Vector{Int}, start::Vector{Float64}, stop::Vector{Float64},
                       category::Vector}

Return the intervals of `states`, one row per lane and one column per *Step*, cut where a
lane's state changes: a lane's state at *Step* `k` holds from `edges[k]` to `edges[k + 1]`.
A state of `nothing` or `missing` makes no interval, a gap in its lane. The intervals come
lane by lane, each lane's in time.

Reads `states` *Step* by *Step*, in the order a matrix is stored.

Throws `DimensionMismatch` for `edges` with not one more value than `states` has columns.
"""
function _state_intervals(edges::AbstractVector, states::AbstractMatrix)
    length(edges) == size(states, 2) + 1 || throw(
        DimensionMismatch(
            "$(length(edges)) edges for $(size(states, 2)) Steps; expected one more " *
            "edge than Steps, the start of each Step and the end of the last",
        ),
    )
    lane, start, stop = Int[], Float64[], Float64[]
    category = Vector{nonmissingtype(Base.nonnothingtype(eltype(states)))}()
    # The Step each lane's current state began at; a lane's interval is written when its
    # state changes, or at the last Step.
    began = fill(firstindex(states, 2), size(states, 1))
    for step in axes(states, 2), row in axes(states, 1)
        state = states[row, step]
        step == lastindex(states, 2) || !isequal(states[row, step + 1], state) || continue
        if !(state === nothing || state === missing)
            push!(lane, row)
            push!(start, edges[began[row]])
            push!(stop, edges[step + 1])
            push!(category, state)
        end
        began[row] = step + 1
    end
    order = sortperm(collect(zip(lane, start)))
    return (;
        lane=lane[order], start=start[order], stop=stop[order], category=category[order]
    )
end

"""
    _limit_lanes(edges::AbstractVector, lines::AbstractMatrix, limits::AbstractVector,
                 gates::AbstractVector, bands::AbstractVector, worse::Symbol;
                 conventions...)
        -> @NamedTuple{intervals, totals}

Return the excursions of each group's line, a row of `lines`, over its limit, counted by
[`_excursions`](@ref) with its gate and band: `intervals`, one `:over` interval per
excursion, its lane the row; and `totals`, the table a sign-off quotes, one row per group,
with columns `count`, the excursions; `time_over`, the time over the limit in all; and
`rise`, the fastest rise, `NaN` where none was measured; the times in seconds. `conventions`
are passed to `_excursions`.
"""
function _limit_lanes(
    edges::AbstractVector,
    lines::AbstractMatrix,
    limits::AbstractVector,
    gates::AbstractVector,
    bands::AbstractVector,
    worse::Symbol;
    conventions...,
)
    lane, start, stop = Int[], Float64[], Float64[]
    count, time_over, rise = Int[], Float64[], Float64[]
    for row in axes(lines, 1)
        found = _excursions(
            edges,
            view(lines, row, :),
            limits[row],
            gates[row],
            bands[row],
            worse;
            conventions...,
        )
        append!(lane, fill(row, length(found.start)))
        append!(start, found.start)
        append!(stop, found.stop)
        push!(count, length(found.start))
        push!(time_over, found.time_over)
        measured = filter(isfinite, found.rise)
        push!(rise, isempty(measured) ? NaN : minimum(measured))
    end
    intervals = (; lane, start, stop, category=fill(:over, length(lane)))
    return (; intervals, totals=(; count, time_over, rise))
end

"""
    _column_worst(edges::AbstractVector, values::AbstractMatrix, columns::Integer,
                  worse::Symbol)
        -> @NamedTuple{edges::Vector{Float64}, values::Matrix{Float64}}

Return `values`, one row per lane and one column per *Step* held from `edges[k]` to
`edges[k + 1]`, reduced to `columns` equal slices of their span where they have more
*Steps* than that: each slice's worst value of each lane, the lowest where `worse` is
`:lower` and the highest otherwise, `NaN` where it holds none that is finite. Fewer *Steps*
are returned as they are, but for a value that is not finite, which becomes `NaN`. A *Step*
counts in every slice it overlaps.
"""
function _column_worst(
    edges::AbstractVector, values::AbstractMatrix, columns::Integer, worse::Symbol
)
    if size(values, 2) <= columns
        kept = [isfinite(value) ? Float64(value) : NaN for value in values]
        return (; edges=Float64.(edges), values=kept)
    end
    first_time, last_time = Float64(first(edges)), Float64(last(edges))
    width = (last_time - first_time) / columns
    column_edges = [first_time + column * width for column in 0:columns]
    cells = fill(NaN, size(values, 1), columns)
    pick(a, b) =
        if isnan(a)
            b
        elseif worse === :lower
            min(a, b)
        else
            max(a, b)
        end
    column_of(time) = clamp(floor(Int, (time - first_time) / width) + 1, 1, columns)
    for step in axes(values, 2)
        # A Step longer than a column reaches every column it overlaps.
        from, to = column_of(edges[step]), column_of(prevfloat(Float64(edges[step + 1])))
        for column in from:to, lane in axes(values, 1)
            value = values[lane, step]
            isfinite(value) && (cells[lane, column] = pick(cells[lane, column], value))
        end
    end
    return (; edges=column_edges, values=cells)
end

"""
    _run_lane_lines(run::ChipRun, selection, quantity::Quantity, reduction)
        -> @NamedTuple{names::Vector{String}, paths::Vector{String}, edges::Vector{Float64},
                       values::Matrix{Float64}}

Return the groups of `run` that `selection` names, or the *Nodes* that part the chip, with
their names and paths, and each group's line over the run's *Steps*, reduced as a
`groupplot` reduces it, the run's start left out, in the unit `quantity` is shown in, as
[`_run_group_series`](@ref) converts it: one row per group and one column per *Step*, each
held from `edges[k]` to `edges[k + 1]`, in seconds.
"""
function _run_lane_lines(run::ChipRun, selection, quantity::Quantity, reduction)
    (; members, names, paths) = _run_groups(run, selection)
    reduction = something(reduction, _default_reduction(quantity))
    series = _run_group_series(run, members, quantity, reduction, false)
    # A temperature starts with the run's start, at time 0, which is no Step; a power
    # starts with its first Step, which begins at time 0.
    values = series.values[:, (series.from_start ? 2 : 1):end]
    edges = series.from_start ? series.times : [0.0; series.times]
    return (; names, paths, edges, values)
end
