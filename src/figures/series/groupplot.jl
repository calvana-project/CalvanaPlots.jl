# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# Each group's values over time as one line, its lines a `timeplot` held within it, and the
# band of its spread behind each line.

"""
    groupplot(times, values; groups=nothing, names=nothing, quantity=nothing,
              reduction=nothing, band=nothing, <keyword arguments>)
    groupplot(run::ChipRun[, selection]; quantity=TEMPERATURE, units=:plot,
              reduction=nothing, band=nothing, <keyword arguments>)
    groupplot(position::GridPosition, args...; <keyword arguments>)

Draw each group's values over time as one line, its series or its *Tiles* reduced to one
value at each time, and a band behind it from the group's lowest value to its highest.
`groupplot` returns the figure, the axis and the plot, which holds the lines and the bands,
so that deleting it removes both; given a `position`, such as `figure[1, 2]`, it draws there
and returns the axis and the plot. The lines are drawn as a [`timeplot`](@ref), so its axes,
units, legend, downsampling and further calls into one axis hold here too, a `timeplot` and
a `groupplot` in one axis among them.

- From plain numbers, `values` holds one series a row, one column per time in `times`,
  in s, and `groups` one group number per series, from 1; left out, each series is a group.
  A group number with no series is a gap. The values are in the figure's `units` of
  `quantity`, as `timeplot` takes them: a temperature in °C, or in K with
  `units=:engine`.
- From a `run`, the groups are the *Tiles* each item of `selection` names, as `timeplot`
  takes it: a *Tile*'s number, a path such as `"/GPU"`, a domain, or a vector of them. Left
  out, they are the *Nodes* of the first level of the *Leaf* paths that parts the chip,
  `GPU`, `CPU` and `NPU` where every *Tile* is under `/SoC`; where no *Tile* has a *Leaf*,
  there are none, and the figure is empty, with a warning. The `quantity` is
  [`TEMPERATURE`](@ref), drawn from the run's start, or [`POWER`](@ref), drawn at the end of
  each *Step*: the power of a group's *Tiles*, as the engine's `tile_power` shares each
  input's power among them. The run's values are converted into the figure's `units`
  before they are reduced.

# Reduction and band

`reduction` is any function from a group's values at one time to one value: `maximum`,
`minimum`, `sum`, `Statistics.mean`, `v -> quantile(v, 0.9)`. It is given a copy of the
group's values, in the figure's units, so it may change them. A group with a value that is
not finite at a time has a gap there, in its line and its band, whatever the reduction.
Left out, it follows the quantity, as [`Quantity`](@ref) says: the sum of an additive
quantity, such as power; the worst of one with a way that is worse, the hottest *Tile* of a
temperature, the least margin of a margin; and the mean of any other quantity and of plain
numbers.

`band` draws, behind each line, the group's lowest and highest value at each time, in the
group's colour; left out, it is drawn unless the quantity is additive and no `reduction` is
given.

# Errors

The errors of [`timeplot`](@ref), and `ArgumentError` for a run's `quantity` that is neither
a temperature nor a power, and for a *Tile* number the chip does not hold.

# Examples
```jldoctest
julia> using CalvanaPlots

julia> values = [30.0 50.0 40.0; 70.0 80.0 60.0];  # two Tiles of one group, in °C

julia> figure, axis, plot = groupplot(
           [0.001, 0.002, 0.003], values; groups=[1, 1], quantity=CalvanaPlots.TEMPERATURE
       );

julia> plot.values[]  # the hottest Tile at each time, in °C
1×3 Matrix{Float64}:
 70.0  80.0  60.0
```
"""
Makie.@recipe GroupPlot (times, values) begin
    "Each group's name, by row; left out, `Series 1`, `Series 2`, …"
    names = nothing
    "The `Quantity` the values are, such as `TEMPERATURE`, or `nothing` for plain numbers."
    quantity = nothing
    "The units the values are in and shown in: `:plot`, the quantity's unit, or `:engine`."
    units = :plot
    "The colours the groups take in turn."
    colors = _group_colors()
    "The unit of the time axis, such as `\"ms\"`; left out, the one that reads best."
    time_unit = nothing
    "Whether the legend names the groups; left out, where they are few enough."
    legend = nothing
    "The width of a line."
    linewidth = _STYLE.line_width
    "Each group's lowest value at each time, a matrix as `values`, or `nothing`: no band."
    low = nothing
    "Each group's highest value at each time, a matrix as `values`, or `nothing`: no band."
    high = nothing
    "The opacity of the bands."
    band_alpha = _STYLE.band_alpha
end

"""
    Makie.plot!(plot::GroupPlot)

Draw a [`groupplot`](@ref): its lines as a `timeplot`, and, where it has the lowest and
highest values, each group's band behind its line, in the line's colour.
"""
function Makie.plot!(plot::GroupPlot)
    lines = timeplot!(
        plot,
        plot.times,
        plot.values;
        names=plot.names,
        quantity=plot.quantity,
        units=plot.units,
        colors=plot.colors,
        time_unit=plot.time_unit,
        legend=plot.legend,
        linewidth=plot.linewidth,
    )
    low, high = Makie.to_value(plot.low), Makie.to_value(plot.high)
    (low === nothing || high === nothing) && return plot
    times = Makie.to_value(plot.times)
    factor = Makie.to_value(lines.shown_time_unit).factor
    colors = Makie.to_value(lines.colors)
    for group in axes(low, 1)
        points = _band_points(
            times, view(low, group, :), view(high, group, :), factor, _STYLE.columns
        )
        color = Makie.RGBAf(
            Makie.RGBf(_group_color(colors, group)), Makie.to_value(plot.band_alpha)
        )
        band = Makie.band!(
            plot, points.x, points.low, points.high; color, inspectable=false
        )
        Makie.translate!(band, 0, 0, -1)  # behind the lines
    end
    return plot
end

"""
    _held_timeplots(plot::GroupPlot) -> Vector{TimePlot}

Return the `timeplot` a `groupplot` draws its lines as, so that the axis it is drawn in
counts its groups, colours and quantity with any `timeplot` beside it.
"""
_held_timeplots(plot::GroupPlot) = [child for child in plot.plots if child isa TimePlot]

"""
    _add_to_key!(parts, plot::GroupPlot, axis)

Add to the key of `axis` the groups of `plot`, as the `timeplot` drawing its lines adds
them.
"""
function _add_to_key!(parts, plot::GroupPlot, axis)
    foreach(held -> _add_to_key!(parts, held, axis), _held_timeplots(plot))
    return nothing
end

"""
    groupplot!(axis, times, values; <keyword arguments>)
    groupplot!(axis, run::ChipRun[, selection]; <keyword arguments>)

Draw a [`groupplot`](@ref) into `axis` and return the plot: in the axis's time unit, and
after the colours the lines already there used, where it holds a `timeplot` or a
`groupplot`.
"""
function groupplot!(
    axis::Makie.Axis,
    times::AbstractVector{<:Real},
    values::AbstractMatrix{<:Real};
    groups=nothing,
    names=nothing,
    quantity=nothing,
    reduction=nothing,
    band=nothing,
    kwargs...,
)
    attributes = Dict{Symbol,Any}(kwargs)
    attributes[:units] = _joined_units(axis, get(attributes, :units, nothing))
    # Checked as a timeplot checks its values, before anything is made.
    _check_timeplot(times, values, (; groups, names, quantity, attributes...))
    members = _series_members(groups, size(values, 1))
    (; reduction, band) = _group_reduction(quantity, reduction, band)
    series = _reduced_series(
        step -> view(values, :, step), size(values, 2), members, reduction, band
    )
    return _plot_groups!(axis, times, series, names, quantity, attributes)
end

function groupplot!(
    axis::Makie.Axis,
    run::ChipRun,
    selection=nothing;
    quantity::Quantity=TEMPERATURE,
    units=nothing,
    reduction=nothing,
    band=nothing,
    kwargs...,
)
    units = _joined_units(axis, units)
    shown = _in_units(quantity, units)
    (; members, names) = _run_groups(run, selection)
    (; reduction, band) = _group_reduction(quantity, reduction, band)
    series = _run_group_series(run, members, shown, reduction, band)
    attributes = Dict{Symbol,Any}(kwargs)
    attributes[:units] = units
    return _plot_groups!(axis, series.times, series, names, quantity, attributes)
end

function groupplot(
    times::AbstractVector{<:Real}, values::AbstractMatrix{<:Real}; figure=(;), kwargs...
)
    return _figure_form(_series_in!, figure, groupplot!, times, values; kwargs...)
end

function groupplot(run::ChipRun, selection=nothing; figure=(;), kwargs...)
    return _figure_form(_series_in!, figure, groupplot!, run, selection; kwargs...)
end

"""
    _plot_groups!(axis, times, series, names, quantity, attributes) -> GroupPlot

Draw each group's reduced values in `series` into `axis`, named by `names`, with its band
where `series` holds the lowest and highest values, as a timeplot joins an axis.
"""
function _plot_groups!(axis, times, series, names, quantity, attributes)
    attributes[:names] = names
    attributes[:quantity] = quantity
    attributes[:low] = series.low
    attributes[:high] = series.high
    return _plot_series!(axis, GroupPlot, times, series.values, attributes)
end

function groupplot(position::Makie.GridPosition, args...; kwargs...)
    return _position_form(_series_in!, position, groupplot!, args...; kwargs...)
end
