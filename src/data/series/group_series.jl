# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# What a group's line over time needs beyond its values, free of any plotting library: the
# reduction and band chosen, the band's points, and the series of each group of plain
# numbers.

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
