# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# How far the worst group stands from the others over time, drawn as one line coloured by
# the group that leads, through `groupplot`'s recipe.

"""
    leadplot(times, values; groups=nothing, names=nothing, quantity=nothing,
             reduction=nothing, <keyword arguments>)
    leadplot(run::ChipRun[, selection]; quantity=TEMPERATURE, units=:plot,
             reduction=nothing, <keyword arguments>)
    leadplot(position::GridPosition, args...; <keyword arguments>)
    leadplot!(axis, args...; <keyword arguments>)

Draw, over time, how far the worst group stands from the others: the lead, the distance from
the worst group to the median of all the groups, the worst one included. The line takes the
colour of the group that leads, the colour a [`groupplot`](@ref) of the same groups gives
it, also where other lines share the axis, and the legend names the groups that lead at some
time. `leadplot` returns the figure, the axis and the plot; given a `position`, such as
`figure[1, 2]`, it draws there and returns the axis and the plot; `leadplot!` draws into an
existing axis and returns the plot.

- Each group is first reduced to one value at each time, as [`groupplot`](@ref) reduces it:
  `reduction` if given, or the quantity's default, the hottest *Tile* of a temperature.
- Which group is worst follows the quantity's `worse`: the highest for `:higher`, the lowest
  for `:lower`, and for `:none` and plain numbers the one farthest from the median either
  way. A lead is never negative. A group with a value that is not finite at a time takes
  no part then.
- With two groups the median is their midpoint, so the lead is half their difference.
- The lead is drawn as a difference of the quantity, in the figure's `units`, as
  [`timeplot`](@ref) takes them, a temperature's in K either way, on an axis labelled
  `Lead`.

The groups are given as [`groupplot`](@ref) takes them: from plain numbers, `values` one
series a row and `groups` one group number per series; from a `run`, the *Tiles* each item
of `selection` names, or, left out, the *Nodes* of the first level of the *Leaf* paths that
parts the chip. Fewer than two groups draw an empty figure, with a warning.

# Errors

The errors of [`groupplot`](@ref).

# Examples
```jldoctest
julia> using CalvanaPlots

julia> values = [92.0 80.0; 75.0 95.0; 71.0 70.0];  # three groups, two times

julia> figure, axis, plot = leadplot([1.0, 2.0], values; names=["GPU", "NPU", "IO"]);

julia> plot.names[]  # the groups that lead at some time
2-element Vector{String}:
 "GPU"
 "NPU"
```
"""
function leadplot(
    times::AbstractVector{<:Real}, values::AbstractMatrix{<:Real}; figure=(;), kwargs...
)
    return _figure_form(_series_in!, figure, leadplot!, times, values; kwargs...)
end

function leadplot(run::ChipRun, selection=nothing; figure=(;), kwargs...)
    return _figure_form(_series_in!, figure, leadplot!, run, selection; kwargs...)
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
    attributes[:units] = _joined_units(axis, get(attributes, :units, nothing))
    # Checked as a timeplot checks its values, before anything is made.
    _check_timeplot(times, values, (; groups, names, quantity, attributes...))
    members = _series_members(groups, size(values, 1))
    reduction = something(reduction, _default_reduction(quantity))
    reduced = _reduced_series(
        step -> view(values, :, step), size(values, 2), members, reduction, false
    )
    names = something(names, ["Series $group" for group in eachindex(members)])
    return _plot_lead!(axis, times, reduced.values, names, quantity, attributes)
end

function leadplot!(
    axis::Makie.Axis,
    run::ChipRun,
    selection=nothing;
    quantity::Quantity=TEMPERATURE,
    units=nothing,
    reduction=nothing,
    kwargs...,
)
    units = _joined_units(axis, units)
    (; members, names) = _run_groups(run, selection)
    reduction = something(reduction, _default_reduction(quantity))
    series = _run_group_series(run, members, _in_units(quantity, units), reduction, false)
    attributes = Dict{Symbol,Any}(kwargs)
    attributes[:units] = units
    return _plot_lead!(axis, series.times, series.values, names, quantity, attributes)
end

"""
    _plot_lead!(axis, times, values, names, quantity, attributes) -> GroupPlot

Draw the lead of the groups whose values are the rows of `values` into `axis`: one line in
the colour of the group that leads at each time, each group's colour its turn in the group
colours, named by `names`; with a warning where fewer than two groups are given.
"""
function _plot_lead!(axis, times, values, names, quantity, attributes)
    size(values, 1) >= 2 || @warn(
        "a lead needs at least two groups; $(size(values, 1)) given, so nothing is drawn"
    )
    (; lead, leader) = _lead_series(values, _worse(quantity))
    leading = _leader_rows(lead, leader)
    palette = get(_group_colors, attributes, :colors)
    attributes[:colors] = [_group_color(palette, group) for group in leading.groups]
    attributes[:names] = names[leading.groups]
    attributes[:quantity] = _lead_quantity(
        _in_units(quantity, get(attributes, :units, :plot))
    )
    attributes[:low] = attributes[:high] = nothing
    plot = _plot_series!(
        axis, GroupPlot, times, leading.values, attributes; shift_colors=false
    )
    quantity === nothing && _label_if_empty!(axis, :ylabel, "Lead")
    return plot
end

function leadplot(position::Makie.GridPosition, args...; kwargs...)
    return _position_form(_series_in!, position, leadplot!, args...; kwargs...)
end
