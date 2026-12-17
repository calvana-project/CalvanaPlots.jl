# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# How far the worst group stands from the others over time, free of any plotting library:
# what a lead's line draws, and which group leads at each time.

"""
    _lead_series(values::AbstractMatrix, worse::Symbol)
        -> @NamedTuple{lead::Vector{Float64}, leader::Vector{Int}}

Return, at each time, a column of `values`, one row per group, how far the worst group
stands from the median of all the groups, itself included, and which group that is, its row,
`0` where fewer than two groups have a value. `worse` says which group is worst: `:higher`,
the highest, by how far it is above the median; `:lower`, the lowest, by how far it is
below; `:none`, the farthest from the median either way. A lead is never negative. A group
whose value is `NaN` or infinite takes no part at that time.
"""
function _lead_series(values::AbstractMatrix, worse::Symbol)
    ntimes, ngroups = size(values, 2), size(values, 1)
    lead = fill(NaN, ntimes)
    leader = zeros(Int, ntimes)
    # Made once: the rows with a value, their values, a copy the median sorts, and each
    # one's distance from the median.
    rows = Int[]
    present = Float64[]
    scratch = Float64[]
    distance = Float64[]
    sizehint!.((rows, present, scratch, distance), ngroups)
    for time in 1:ntimes
        empty!(rows)
        for row in 1:ngroups
            isfinite(values[row, time]) && push!(rows, row)
        end
        length(rows) >= 2 || continue
        resize!(present, length(rows))
        present .= view(values, rows, time)
        centre = median!(copyto!(resize!(scratch, length(rows)), present))
        resize!(distance, length(rows))
        if worse === :higher
            distance .= present .- centre
        elseif worse === :lower
            distance .= centre .- present
        else
            distance .= abs.(present .- centre)
        end
        best = argmax(distance)
        lead[time], leader[time] = distance[best], rows[best]
    end
    return (; lead, leader)
end

"""
    _leader_rows(lead::AbstractVector, leader::AbstractVector{<:Integer})
        -> @NamedTuple{groups::Vector{Int}, values::Matrix{Float64}}

Return the groups that lead at some time, in the order of their rows, and the lead as one
row for each, its values where that group leads and `NaN` elsewhere, so that drawn as lines
in each group's colour they make one line coloured by its leader. Where the leader changes,
the new leader's first value is also the old leader's last, so the line has no gap.
"""
function _leader_rows(lead::AbstractVector, leader::AbstractVector{<:Integer})
    groups = sort!(unique(filter(!=(0), leader)))
    values = fill(NaN, length(groups), length(lead))
    row = Dict(group => k for (k, group) in enumerate(groups))
    for time in eachindex(lead)
        leader[time] == 0 && continue
        values[row[leader[time]], time] = lead[time]
        if time > 1 && leader[time - 1] != 0 && leader[time - 1] != leader[time]
            values[row[leader[time - 1]], time] = lead[time]
        end
    end
    return (; groups, values)
end

"""
    _lead_quantity(quantity) -> Union{Quantity,Nothing}

Return the quantity a lead of `quantity`'s values is drawn as, labelled `Lead`: a
difference of its values, worse higher, in the unit [`_difference_unit`](@ref) gives, and
named `:lead`, a name the engine gives no values in, so that nothing converts its values;
`nothing` for plain numbers.
"""
_lead_quantity(::Nothing) = nothing
function _lead_quantity(quantity::Quantity)
    # Named `:lead`, not after `quantity`: the values a lead is drawn from are already in
    # their figure's units, and a name the engine gives would have them converted again.
    unit = _difference_unit(quantity)
    return Quantity(:lead; label="Lead", unit, worse=:higher)
end
