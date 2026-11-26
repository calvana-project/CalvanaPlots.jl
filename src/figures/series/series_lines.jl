# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# What a figure over time draws, free of any plotting library: its series as one line,
# downsampled, in the units shown.

"""
    _series_matrix(values::AbstractVecOrMat{<:Real}) -> AbstractMatrix

Return `values` as series by rows: a vector is one series, a matrix holds one per row.
"""
_series_matrix(values::AbstractVector{<:Real}) = reshape(values, 1, :)
_series_matrix(values::AbstractMatrix{<:Real}) = values

"""
    _check_series(times, values::AbstractMatrix, groups, names)

Throw `ArgumentError` for a time that is `NaN` or infinite; `DimensionMismatch` for `values`
with not one column per time, or `groups` with not one number per series; `ArgumentError`
for a group number below 1, and for `names` with no name for some group, each series being a
group of its own where `groups` is `nothing`.
"""
function _check_series(times, values::AbstractMatrix, groups, names)
    for time in times
        isfinite(time) ||
            throw(ArgumentError("a time is $time; expected finite times, in s"))
    end
    size(values, 2) == length(times) || throw(
        DimensionMismatch(
            "$(size(values, 2)) values per series for $(length(times)) times; " *
            "expected one per time",
        ),
    )
    count = size(values, 1)
    if groups !== nothing
        length(groups) == count || throw(
            DimensionMismatch(
                "$(length(groups)) groups for $count series; " *
                "expected one group number per series",
            ),
        )
        all(>=(1), groups) ||
            throw(ArgumentError("a group number is $(minimum(groups)); expected 1 or more"))
        count = maximum(groups; init=0)
    end
    names === nothing ||
        length(names) >= count ||
        throw(
            ArgumentError(
                "$(length(names)) names for $count groups; expected one per group"
            ),
        )
    return nothing
end

"""
    _series_lines(times, values::AbstractMatrix, groups, quantity, factor::Real, columns)
        -> @NamedTuple{x::Vector{Float64}, y::Vector{Float64}, group::Vector{Int}}

Return every series of `values`, one per row over `times` in s, as one line broken by a
`NaN` point after each series: `x` in the time unit of `factor` seconds; `y` in the unit
`quantity` is shown in, or as given where it is `nothing`; each series downsampled to
`columns` pixel columns by [`_m4_indices`](@ref); and `group`, the group of each point, from
`groups`, one per series.
"""
function _series_lines(
    times, values::AbstractMatrix, groups, quantity, factor::Real, columns::Integer
)
    x, y, group = Float64[], Float64[], Int[]
    for row in axes(values, 1)
        series = view(values, row, :)
        kept = _m4_indices(times, series, columns)
        append!(x, (times[i] / factor for i in kept))
        start = length(y) + 1
        append!(y, (Float64(series[i]) for i in kept))
        _to_shown_unit!(view(y, start:length(y)), quantity)
        append!(group, Iterators.repeated(groups[row], length(kept) + 1))
        push!(x, NaN)
        push!(y, NaN)
    end
    return (; x, y, group)
end
