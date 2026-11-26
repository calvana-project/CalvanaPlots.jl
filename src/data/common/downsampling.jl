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
visualization-oriented time series data aggregation*, VLDB 2014). The line then draws the
same pixels as with every point, and no peak is lost. The first `NaN` of a slice is kept
too, so that a gap in the series stays a gap.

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
