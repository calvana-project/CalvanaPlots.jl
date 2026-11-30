# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# How far the worst block stands from the others over time, free of any plotting library:
# what a lead's line draws, and which block leads at each time.

"""
    _lead_series(values::AbstractMatrix, worse::Symbol)
        -> @NamedTuple{lead::Vector{Float64}, leader::Vector{Int}}

Return, at each time, a column of `values`, one row per block, how far the worst block
stands from the median of all the blocks, itself included, and which block that is, its row,
`0` where fewer than two blocks have a value. `worse` says which block is worst: `:higher`,
the highest, by how far it is above the median; `:lower`, the lowest, by how far it is
below; `:none`, the farthest from the median either way. A lead is never negative. A block
whose value is `NaN` takes no part at that time.
"""
function _lead_series(values::AbstractMatrix, worse::Symbol)
    ntimes = size(values, 2)
    lead = fill(NaN, ntimes)
    leader = zeros(Int, ntimes)
    present = Vector{Float64}(undef, size(values, 1))
    for time in 1:ntimes
        rows = [row for row in axes(values, 1) if !isnan(values[row, time])]
        length(rows) >= 2 || continue
        resize!(present, length(rows))
        present .= view(values, rows, time)
        centre = median(present)
        distance = if worse === :higher
            present .- centre
        elseif worse === :lower
            centre .- present
        else
            abs.(present .- centre)
        end
        best = argmax(distance)
        lead[time], leader[time] = distance[best], rows[best]
    end
    return (; lead, leader)
end

"""
    _leader_rows(lead::AbstractVector, leader::AbstractVector{<:Integer})
        -> @NamedTuple{blocks::Vector{Int}, values::Matrix{Float64}}

Return the blocks that lead at some time, in the order of their rows, and the lead as one
row for each, its values where that block leads and `NaN` elsewhere, so that drawn as lines
in each block's colour they make one line coloured by its leader. Where the leader changes,
the new leader's first value is also the old leader's last, so the line has no gap.
"""
function _leader_rows(lead::AbstractVector, leader::AbstractVector{<:Integer})
    blocks = sort!(unique(filter(!=(0), leader)))
    values = fill(NaN, length(blocks), length(lead))
    row = Dict(block => k for (k, block) in enumerate(blocks))
    for time in eachindex(lead)
        leader[time] == 0 && continue
        values[row[leader[time]], time] = lead[time]
        if time > 1 && leader[time - 1] != 0 && leader[time - 1] != leader[time]
            values[row[leader[time - 1]], time] = lead[time]
        end
    end
    return (; blocks, values)
end

"""
    _lead_quantity(quantity) -> Union{Quantity,Nothing}

Return the quantity a lead of `quantity` is drawn as: a difference, so in its scale with no
offset, named `Lead`; in its unit, but for a quantity with an offset, whose difference takes
the unit of [`TEMPERATURE_DIFFERENCE`](@ref); `nothing` for plain numbers.
"""
_lead_quantity(::Nothing) = nothing
function _lead_quantity(quantity::Quantity)
    unit = iszero(quantity.offset) ? quantity.unit : TEMPERATURE_DIFFERENCE.unit
    return Quantity(:lead, "Lead", unit, quantity.scale, 0.0; worse=:higher)
end
