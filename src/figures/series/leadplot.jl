# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# How far the worst block stands from the others over time, drawn as one line coloured by the
# block that leads, through `groupplot`'s recipe.

"""
    leadplot(times, values; groups=nothing, names=nothing, quantity=nothing,
             reduction=nothing, <keyword arguments>)
    leadplot(run::ChipRun[, selection]; quantity=TEMPERATURE, reduction=nothing,
             <keyword arguments>)
    leadplot!(axis, args...; <keyword arguments>)

Draw, over time, how far the worst block stands from the others: the **lead**, the distance
from the worst block to the median of all the blocks, the worst one included. The line takes
the colour of the block that leads, the one a [`groupplot`](@ref) of the same blocks gives
it, and the legend names the blocks that lead at some time. `leadplot` returns the figure,
the axis and the plot; `leadplot!` draws into an existing axis and returns the plot.

- Each block is first reduced to one value at each time, as [`groupplot`](@ref) reduces it:
  `reduction` if given, or the quantity's default, the hottest *Tile* of a temperature.
- Which block is worst follows the quantity's `worse`: the highest for `:higher`, the lowest
  for `:lower`, and for `:none` and plain numbers the one farthest from the median either
  way. A lead is never negative.
- With two blocks the median is their midpoint, so the lead is half their difference.
- The lead is drawn as a difference of the quantity: in its unit, a temperature's in K, and
  labelled `Lead`.

The blocks are given as [`groupplot`](@ref) takes its groups: from plain numbers, `values`
one series a row and `groups` one group number per series; from a `run`, the *Tiles* each
item of `selection` names, or, left out, the *Nodes* of the first level of the *Leaf* paths
that parts the chip. Fewer than two blocks draw an empty figure, with a warning.

# Errors

The errors of [`groupplot`](@ref).

# Examples
```jldoctest
julia> using CalvanaPlots

julia> values = [92.0 80.0; 75.0 95.0; 71.0 70.0];  # three blocks, two times

julia> figure, axis, plot = leadplot([1.0, 2.0], values; names=["GPU", "NPU", "IO"]);

julia> plot.names[]  # the blocks that lead at some time
2-element Vector{String}:
 "GPU"
 "NPU"
```
"""
function leadplot(
    times::AbstractVector{<:Real},
    values::AbstractMatrix{<:Real};
    figure=(;),
    axis=(;),
    kwargs...,
)
    return _series_figure(leadplot!, figure, axis, times, values; kwargs...)
end

function leadplot(run::ChipRun, selection=nothing; figure=(;), axis=(;), kwargs...)
    return _series_figure(leadplot!, figure, axis, run, selection; kwargs...)
end

"""
    leadplot!(axis, times, values; <keyword arguments>)
    leadplot!(axis, run::ChipRun[, selection]; <keyword arguments>)

Draw a [`leadplot`](@ref) into `axis` and return the plot.
"""
function leadplot!(
    axis::Makie.Axis,
    times::AbstractVector{<:Real},
    values::AbstractMatrix{<:Real};
    groups=nothing,
    names=nothing,
    quantity=nothing,
    reduction=nothing,
    kwargs...,
)
    attributes = Dict{Symbol,Any}(kwargs)
    # Checked as a timeplot checks its values, before anything is made.
    _check_timeplot(times, values, (; groups, names, quantity, attributes...))
    members = _series_members(groups, size(values, 1))
    reduction = something(reduction, _default_reduction(quantity))
    blocks = _reduced_series(
        step -> view(values, :, step), size(values, 2), members, reduction, false
    )
    names = something(names, ["Series $block" for block in eachindex(members)])
    return _plot_lead!(axis, times, blocks.values, names, quantity, attributes)
end

function leadplot!(
    axis::Makie.Axis,
    run::ChipRun,
    selection=nothing;
    quantity::Quantity=TEMPERATURE,
    reduction=nothing,
    kwargs...,
)
    (; members, names) = _run_groups(run, selection)
    reduction = something(reduction, _default_reduction(quantity))
    series = _run_group_series(run, members, quantity, reduction, false)
    return _plot_lead!(
        axis, series.times, series.values, names, quantity, Dict{Symbol,Any}(kwargs)
    )
end

"""
    _plot_lead!(axis, times, blocks, names, quantity, attributes) -> GroupPlot

Draw the lead of `blocks`, each block's values a row, into `axis`: one line in the colour of
the block that leads at each time, each block's colour its turn in the group colours, named
by `names`; with a warning where fewer than two blocks are given.
"""
function _plot_lead!(axis, times, blocks, names, quantity, attributes)
    size(blocks, 1) >= 2 ||
        @warn "a lead needs at least two blocks; $(size(blocks, 1)) given, so nothing is drawn"
    worse = quantity === nothing ? :none : quantity.worse
    (; lead, leader) = _lead_series(blocks, worse)
    leading = _leader_rows(lead, leader)
    palette = get(_group_colors, attributes, :colors)
    attributes[:colors] = [
        palette[mod1(block, length(palette))] for block in leading.blocks
    ]
    attributes[:names] = names[leading.blocks]
    attributes[:quantity] = _lead_quantity(quantity)
    attributes[:low] = attributes[:high] = nothing
    plot = _plot_series!(axis, GroupPlot, times, leading.values, attributes)
    quantity === nothing && isempty(axis.ylabel[]) && (axis.ylabel = "Lead")
    return plot
end
