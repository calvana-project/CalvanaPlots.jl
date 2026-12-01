# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# What a chart of lanes draws, free of any plotting library: the intervals a state sampled
# at every Step is cut into, the merge of intervals thinner than a pixel column, a run's
# stretches over a limit and their totals, and a value behind the lanes reduced to the
# columns.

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
    _merge_intervals(intervals, span, columns::Integer; prefer=nothing)

Return `intervals`, as [`_state_intervals`](@ref) gives them, as a chart `columns` pixels
wide over the times `span` shows them: in a column where a lane changes state more than
once, the lane holds one category across the whole column, and every other interval keeps
its edges exactly. The category a crowded column takes is `prefer` wherever it holds the
column at all, and otherwise the one holding the column longest, a gap included, so that a
column mostly empty stays empty. Neighbouring pieces of one category are joined.

A lane's intervals are taken not to overlap.
"""
function _merge_intervals(intervals, span, columns::Integer; prefer=nothing)
    (; lane, start, stop, category) = intervals
    first_time, last_time = Float64.(span)
    width = (last_time - first_time) / columns
    (width > 0 && !isempty(lane)) || return intervals
    # The column a time falls in, and the one an interval ending at that time ends in.
    column_of(time) = clamp(floor(Int, (time - first_time) / width), 0, columns - 1)
    column_ending(time) = clamp(ceil(Int, (time - first_time) / width) - 1, 0, columns - 1)
    left(column) = first_time + column * width
    merged = (; lane=Int[], start=Float64[], stop=Float64[], category=similar(category, 0))
    for this_lane in unique(lane)
        rows = sort!(findall(==(this_lane), lane); by=row -> start[row])
        # A column is crowded where two or more of the lane's changes of state fall in it.
        changes = Dict{Int,Set{Float64}}()
        for row in rows, time in (start[row], stop[row])
            push!(get!(Set{Float64}, changes, column_of(time)), time)
        end
        crowded = Set(column for (column, times) in changes if length(times) >= 2)
        # How long each category holds each crowded column, in the order they first appear
        # there, so that a tie goes to the first.
        held = Dict{Int,Vector{Pair{eltype(category),Float64}}}()
        pieces = similar(rows, 0)
        piece_start, piece_stop = Float64[], Float64[]
        for row in rows
            from, to = column_of(start[row]), column_ending(stop[row])
            kept_start = from in crowded ? left(from + 1) : start[row]
            kept_stop = to in crowded ? left(to) : stop[row]
            if kept_start < kept_stop
                push!(pieces, row)
                push!(piece_start, kept_start)
                push!(piece_stop, kept_stop)
            end
            for column in unique((from, to))
                column in crowded || continue
                overlap = min(stop[row], left(column + 1)) - max(start[row], left(column))
                totals = get!(Vector{Pair{eltype(category),Float64}}, held, column)
                index = findfirst(pair -> isequal(first(pair), category[row]), totals)
                if index === nothing
                    push!(totals, category[row] => overlap)
                else
                    totals[index] = category[row] => last(totals[index]) + overlap
                end
            end
        end
        lane_start, lane_stop = piece_start, piece_stop
        lane_category = category[pieces]
        for column in crowded
            totals = held[column]
            gap = width - sum(last, totals; init=0.0)
            winner =
                if prefer !== nothing && any(pair -> isequal(first(pair), prefer), totals)
                    prefer
                else
                    longest = totals[argmax(last.(totals))]
                    last(longest) >= gap ? first(longest) : nothing
                end
            winner === nothing && continue
            push!(lane_start, left(column))
            push!(lane_stop, left(column + 1))
            push!(lane_category, winner)
        end
        order = sortperm(lane_start)
        for index in order
            joins =
                !isempty(merged.lane) &&
                last(merged.lane) == this_lane &&
                isequal(last(merged.category), lane_category[index]) &&
                isapprox(last(merged.stop), lane_start[index]; atol=1e-9 * width)
            if joins
                merged.stop[end] = lane_stop[index]
            else
                push!(merged.lane, this_lane)
                push!(merged.start, lane_start[index])
                push!(merged.stop, lane_stop[index])
                push!(merged.category, lane_category[index])
            end
        end
    end
    return merged
end

"""
    _over_states(values::AbstractMatrix, limits::AbstractVector, worse::Symbol)
        -> Matrix{Union{Nothing,Symbol}}

Return, for each group's line, a row of `values`, whether it is over its limit at each
*Step*: `:over` beyond the limit, above it, or below it where `worse` is `:lower`, and
`nothing` otherwise or where the group has no limit, `NaN`.
"""
function _over_states(values::AbstractMatrix, limits::AbstractVector, worse::Symbol)
    over(value, limit) = worse === :lower ? value < limit : value > limit
    return Union{Nothing,Symbol}[
        over(values[row, step], limits[row]) ? :over : nothing for
        row in axes(values, 1), step in axes(values, 2)
    ]
end

"""
    _limit_totals(edges::AbstractVector, line::AbstractVector, limit::Real, band::Real,
                  worse::Symbol) -> @NamedTuple{count::Int, time_over::Float64,
                                                rise::Float64}

Return what a sign-off quotes of a group's line against its limit, its value at the end of
each *Step* `k`, from `edges[k]` to `edges[k + 1]`: `count`, how many times it went over;
`time_over`, how long it was over in all; and `rise`, the fastest of its crossings, each the
time from the last *Step* it stood `band` or more inside the limit to the first *Step* over
it, `NaN` where no crossing came from that far. Over is above the limit, or below it where
`worse` is `:lower`.
"""
function _limit_totals(
    edges::AbstractVector, line::AbstractVector, limit::Real, band::Real, worse::Symbol
)
    lower = worse === :lower
    over(value) = lower ? value < limit : value > limit
    clear(value) = lower ? value >= limit + band : value <= limit - band
    count, time_over, rise = 0, 0.0, Inf
    last_clear = nothing
    for step in eachindex(line)
        value = line[step]
        if over(value)
            time_over += edges[step + 1] - edges[step]
            was_over = step > firstindex(line) && over(line[step - 1])
            if !was_over
                count += 1
                last_clear === nothing ||
                    (rise = min(rise, edges[step + 1] - edges[last_clear + 1]))
                last_clear = nothing
            end
        elseif clear(value)
            last_clear = step
        end
    end
    return (; count, time_over, rise=isfinite(rise) ? rise : NaN)
end

"""
    _column_worst(edges::AbstractVector, values::AbstractMatrix, columns::Integer,
                  worse::Symbol) -> @NamedTuple{edges::Vector{Float64}, values::Matrix{Float64}}

Return `values`, one row per lane and one column per *Step* held from `edges[k]` to
`edges[k + 1]`, reduced to `columns` equal slices of their span where they have more
*Steps* than that: each slice's worst value of each lane, the lowest where `worse` is
`:lower` and the highest otherwise, `NaN` where it holds none that is finite. Fewer *Steps*
are returned as they are.
"""
function _column_worst(
    edges::AbstractVector, values::AbstractMatrix, columns::Integer, worse::Symbol
)
    size(values, 2) <= columns && return (; edges=Float64.(edges), values=Float64.(values))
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
    for step in axes(values, 2)
        column = clamp(floor(Int, (edges[step] - first_time) / width) + 1, 1, columns)
        for lane in axes(values, 1)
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
`groupplot` reduces it, the run's start left out, in the unit `quantity` is shown in: one
row per group and one column per *Step*, each held from `edges[k]` to `edges[k + 1]`, in
seconds.
"""
function _run_lane_lines(run::ChipRun, selection, quantity::Quantity, reduction)
    (; members, names, paths) = _run_groups(run, selection)
    reduction = something(reduction, _default_reduction(quantity))
    series = _run_group_series(run, members, quantity, reduction, false)
    # A temperature starts with the run's start, at time 0, which is no Step; a power
    # starts with its first Step, which begins at time 0.
    values = series.values[:, (series.from_start ? 2 : 1):end]
    _to_shown_unit!(vec(values), quantity)
    edges = series.from_start ? series.times : [0.0; series.times]
    return (; names, paths, edges, values)
end
