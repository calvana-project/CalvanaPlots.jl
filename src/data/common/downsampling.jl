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
The first value that is not finite of a slice is kept too, so that a gap in the series
stays a gap.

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
            if !isfinite(value)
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

# The reduction follows what trace viewers do per pixel column (Paraver, Vampir, Perfetto):
# intervals wider than a column are drawn exactly, and only a crowd of changes is reduced,
# by the time-weighted mode or, for a state that must stay visible, by a priority.

"""
    _bin_intervals(intervals, span, columns::Integer; priority=())

Return `intervals`, columns of one lane's or several lanes' intervals (`lane`, `start`,
`stop`, `category`), as a chart `columns` pixels wide over the times `span` shows them.
Where two of a lane's changes of state fall less than a column apart, each column they touch
is reduced to one category across it: the first of `priority` it holds at all, and
otherwise the category holding it longest, the gaps between intervals competing as a state
of their own, so that a column mostly empty stays empty; a tie goes to the state that came
first in the column, a gap included. Every other interval keeps its edges exactly; a reduced
column joins a neighbour of its category.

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
            # The column a change at a column's left edge closes is the one before it. Times
            # the same within the tolerance of a column are the same time: durations and
            # edges are sums of rounded values.
            on_edge = _equivalent(later, left(column_of(later)); scale=width)
            push!(reduced, max(column_of(later) - on_edge, 0))
        end
        # Each reduced column's pieces of interval, in time: where each starts and stops in
        # the column, and its category.
        held = Dict{Int,Vector{Tuple{Float64,Float64,T}}}()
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
                piece = (
                    max(start[row], left(column)),
                    min(stop[row], left(column + 1)),
                    category[row],
                )
                push!(get!(Vector{Tuple{Float64,Float64,T}}, held, column), piece)
            end
        end
        for column in reduced
            winner = _column_winner(
                get(held, column, Tuple{Float64,Float64,T}[]),
                left(column),
                left(column + 1),
                priority,
            )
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
                _equivalent(last(binned.stop), piece_start; scale=width)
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

"""
    _column_winner(pieces, left, right, priority)

Return the category a reduced column from `left` to `right` shows, given `pieces`, its
intervals' parts in it, `(start, stop, category)` in time: the first of `priority` among
them, and otherwise the state holding the column longest, the time no piece covers counting
as a gap, which wins as `nothing`; between holders whose times are the same within the
tolerance of the column's width, as [`_equivalent`](@ref) tells, the one that came first in
the column. Time no piece covers, within that tolerance of none, is no gap.
"""
function _column_winner(pieces, left, right, priority)
    for wanted in priority
        any(piece -> isequal(piece[3], wanted), pieces) && return wanted
    end
    # Each state with how long it holds the column and when it first appears there.
    holders = Tuple{Any,Float64,Float64}[]
    for (from, to, category) in pieces
        index = findfirst(holder -> isequal(holder[1], category), holders)
        if index === nothing
            push!(holders, (category, to - from, from))
        else
            holders[index] = (category, holders[index][2] + to - from, holders[index][3])
        end
    end
    # Durations and edges are sums of rounded times: each is compared within the tolerance
    # of the column's width.
    width = right - left
    beyond(time, reached) = time > reached && !_equivalent(time, reached; scale=width)
    covered = sum(piece -> piece[2] - piece[1], pieces; init=0.0)
    gap = width - covered
    if beyond(gap, 0.0)
        # The gap first appears at the first time no piece covers.
        cursor = left
        for (from, to, _) in pieces
            beyond(from, cursor) && break
            cursor = max(cursor, to)
        end
        push!(holders, (nothing, gap, cursor))
    end
    isempty(holders) && return nothing
    longest = maximum(holder -> holder[2], holders)
    contenders = filter(holder -> _equivalent(holder[2], longest; scale=width), holders)
    return first(argmin(holder -> holder[3], contenders))
end
