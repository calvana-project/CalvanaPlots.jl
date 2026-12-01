# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# Downsampling a long series before it is drawn, free of any plotting library: a screen
# shows a few thousand columns, and a run may hold a million Steps.

"""
    _m4_indices(x::AbstractVector{<:Real}, y::AbstractVector{<:Real}, columns::Integer)
        -> Vector{Int}

Return, ascending, the indices of the points of the series `y` over `x` that a line drawn
`columns` pixels wide needs: in each of `columns` equal slices of `x`'s span, the first
point, the last, the smallest and the largest (M4: Jugel et al., *M4: a
visualization-oriented time series data aggregation*, VLDB 2014), so that no peak is lost.
The first `NaN` of a slice is kept too, so that a gap in the series stays a gap.

A series of at most `4 * columns` points, or whose `x` spans nothing, is returned whole.
`x` must be ascending, as a run's times are.
"""
function _m4_indices(x::AbstractVector{<:Real}, y::AbstractVector{<:Real}, columns::Integer)
    n = length(x)
    span = n == 0 ? 0.0 : Float64(x[end] - x[begin])
    (n <= 4 * columns || span <= 0) && return collect(1:n)
    slice_of(i) = min(columns - 1, floor(Int, (x[i] - x[begin]) / span * columns))
    kept = Int[]
    candidates = zeros(Int, 5)  # reused for every slice
    start = firstindex(x)
    while start <= lastindex(x)
        slice = slice_of(start)
        stop = start
        while stop < lastindex(x) && slice_of(stop + 1) == slice
            stop += 1
        end
        lowest = highest = gap = 0
        for i in start:stop
            value = y[i]
            if isnan(value)
                gap == 0 && (gap = i)
            else
                (lowest == 0 || value < y[lowest]) && (lowest = i)
                (highest == 0 || value > y[highest]) && (highest = i)
            end
        end
        candidates .= (start, lowest, highest, gap, stop)
        sort!(candidates)
        for i in candidates
            i == 0 || (!isempty(kept) && last(kept) == i) || push!(kept, i)
        end
        start = stop + 1
    end
    return kept
end

"""
    _bin_intervals(intervals, span, columns::Integer; priority=())

Return `intervals`, columns of one lane's or several lanes' intervals (`lane`, `start`,
`stop`, `category`), as a chart `columns` pixels wide over the times `span` shows them,
following what trace viewers do per pixel column. Where two of a lane's changes of state
fall less than a column apart, each column they touch is reduced to one category across
it: the first of `priority` it holds at all, and otherwise the category holding it
longest, the gaps between intervals competing as a state of their own, so that a column
mostly empty stays empty, a tie going to the one that came first. Every other interval
keeps its edges exactly; a reduced column joins a neighbour of its category.

`priority` keeps a brief category visible: given the one category of a lane of yes and no,
it is the per-column maximum, and a single *Step* over a limit is never lost.

A lane's intervals are taken not to overlap.
"""
function _bin_intervals(intervals, span, columns::Integer; priority=())
    (; lane, start, stop, category) = intervals
    first_time, last_time = Float64.(span)
    width = (last_time - first_time) / columns
    (width > 0 && !isempty(lane)) || return intervals
    column_of(time) = clamp(floor(Int, (time - first_time) / width), 0, columns - 1)
    left(column) = first_time + column * width
    T = eltype(category)
    binned = (; lane=Int[], start=Float64[], stop=Float64[], category=T[])
    for this_lane in unique(lane)
        rows = sort!(findall(==(this_lane), lane); by=row -> start[row])
        # The lane's changes of state, in time: every start and stop, once.
        changes = sort!(unique!([start[rows]; stop[rows]]))
        reduced = Set{Int}()
        for (earlier, later) in zip(changes, Iterators.drop(changes, 1))
            later - earlier < width || continue
            push!(reduced, column_of(earlier))
            # The column a change at a column's left edge closes is the one before it.
            on_edge = isapprox(later, left(column_of(later)); atol=1e-9 * width)
            push!(reduced, max(column_of(later) - on_edge, 0))
        end
        # How long each category holds each reduced column, in the order they first appear.
        held = Dict{Int,Vector{Pair{T,Float64}}}()
        pieces = Tuple{Float64,Float64,T,Bool}[]  # start, stop, category, from a reduction
        for row in rows
            columns_touched = column_of(start[row]):column_of(prevfloat(stop[row]))
            kept_start, kept_stop = start[row], stop[row]
            first(columns_touched) in reduced &&
                (kept_start = left(first(columns_touched) + 1))
            last(columns_touched) in reduced && (kept_stop = left(last(columns_touched)))
            kept_start < kept_stop &&
                push!(pieces, (kept_start, kept_stop, category[row], false))
            for column in unique((first(columns_touched), last(columns_touched)))
                column in reduced || continue
                overlap = min(stop[row], left(column + 1)) - max(start[row], left(column))
                totals = get!(Vector{Pair{T,Float64}}, held, column)
                index = findfirst(pair -> isequal(first(pair), category[row]), totals)
                if index === nothing
                    push!(totals, category[row] => overlap)
                else
                    (totals[index] = category[row] => last(totals[index]) + overlap)
                end
            end
        end
        for column in reduced
            totals = get(held, column, Pair{T,Float64}[])
            isempty(totals) && continue
            ranked = findfirst(
                wanted -> any(pair -> isequal(first(pair), wanted), totals),
                collect(priority),
            )
            winner = if ranked !== nothing
                collect(priority)[ranked]
            else
                longest = totals[argmax(last.(totals))]
                gap = width - sum(last, totals)
                last(longest) >= gap ? first(longest) : nothing
            end
            winner === nothing ||
                push!(pieces, (left(column), left(column + 1), winner, true))
        end
        sort!(pieces; by=first)
        joined_from_reduction = false
        for (piece_start, piece_stop, piece_category, from_reduction) in pieces
            joins =
                !isempty(binned.lane) &&
                last(binned.lane) == this_lane &&
                isequal(last(binned.category), piece_category) &&
                (from_reduction || joined_from_reduction) &&
                isapprox(last(binned.stop), piece_start; atol=1e-9 * width)
            if joins
                binned.stop[end] = piece_stop
            else
                push!(binned.lane, this_lane)
                push!(binned.start, piece_start)
                push!(binned.stop, piece_stop)
                push!(binned.category, piece_category)
            end
            joined_from_reduction = from_reduction
        end
    end
    return binned
end
