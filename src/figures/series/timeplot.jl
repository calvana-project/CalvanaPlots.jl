# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# A metric over time, drawn by Makie from what `_series_lines` computes; the methods that
# take a run gather its series, and every form labels its axes and adds the legend.

"""
    timeplot(times, values; <keyword arguments>)
    timeplot(run, selection; <keyword arguments>)
    timeplot!(axis, times, values; <keyword arguments>)
    timeplot!(axis, run, selection; <keyword arguments>)

Draw values over time, one line per series, coloured by group, with the axes labelled and a
legend naming the groups. `timeplot` returns the figure, the axis and the plot, and
`timeplot(figure[1, 2], …)` draws into a new axis there; `timeplot!` draws into an existing
`Axis` and returns the plot.

# From a run

`run` is a `ChipRun`, or a record, and `selection` names what to draw, each item a group:

- a *Tile*'s number, a group of one, named `Tile 5`;
- a path, `"/GPU/SM0"`, or a domain, a group of every *Tile* it holds, in one colour, named
  by it;
- a vector of these, one group each: `[3, 5, 8]`, `["/GPU/SM0", "/GPU/SM1"]`.

The values are the *Tiles*' temperatures, given in kelvin and shown in °C, as `quantity`
defaults to [`TEMPERATURE`](@ref) here. A path or a domain needs the chip's catalog, which a
`ChipRun` holds and a record does not.

# From numbers

`times` are in s, ascending. `values` is one series as a vector, or several as the rows of a
matrix, one column per time, as the engine lays out *Tiles* × *Steps*. `groups` holds one
group number per series, from 1, and `names` one name per group; left out, each series is a
group of its own, named `Series 1`, `Series 2`, …

# What is drawn

- The time axis is in the unit that reads best for the times, from ns to s, then `min` and
  `h`, and is labelled with it; the value axis is labelled with `quantity` and its unit,
  where one is given, and the values are converted into that unit.
- Each group takes one colour of `colors` in turn. A group of more than
  $(_STYLE.crowded_group) lines draws them faint, so that they read as one band.
- A `NaN` value leaves a gap in its line.
- A series of more than $(4 * _STYLE.columns) points is downsampled before it is drawn,
  keeping, in each of $(_STYLE.columns) equal slices of the time span, the first, last,
  smallest and largest point, so that no peak is lost. Zooming in shows no more than that.
- `legend` shows the legend, by default where there are $(_STYLE.legend_max_entries) groups
  or fewer. It is made with the plot: setting it later changes nothing. An axis label
  already set is left as it is.
- `figure` and `axis` hold attributes for the figure and the axis `timeplot` makes, as in
  Makie's own plotting functions: `axis=(; title="Die")`.

# Errors

- `DimensionMismatch` for `values` with not one column per time, and for `groups` with not
  one number per series.
- `ArgumentError` for a group number below 1, `names` too few for the groups, a `quantity`
  that is not a [`Quantity`](@ref), an empty selection, and a path or domain given with a
  record.

# Examples
```jldoctest
julia> figure, axis, plot = timeplot(
           [0.001, 0.002, 0.003], [318.15 328.15 338.15]; quantity=CalvanaPlots.TEMPERATURE
       );

julia> (axis.xlabel[], axis.ylabel[])  # the unit read off the times; the quantity's
("Time (ms)", "Temperature (°C)")
```
"""
Makie.@recipe TimePlot (times, values) begin
    "One group number per series, from 1; left out, each series is a group of its own."
    groups = nothing
    "One name per group, which the legend shows; left out, `Series 1`, `Series 2`, …"
    names = nothing
    "The `Quantity` the values are, such as `TEMPERATURE`, or `nothing` for plain numbers."
    quantity = nothing
    "The colours the groups take in turn."
    colors = Makie.wong_colors()
    "The width of a line."
    linewidth = 1.5
end

function Makie.plot!(plot::TimePlot)
    # The compute graph wraps what it throws in an exception of its own, so the values given
    # are checked here first, to fail in the call that gave them with the errors the
    # docstring names; a value set later is checked again where the graph resolves it.
    _check_series(
        Makie.to_value(plot.times),
        _series_matrix(Makie.to_value(plot.values)),
        Makie.to_value(plot.groups),
        Makie.to_value(plot.names),
    )
    _check_quantity(Makie.to_value(plot.quantity))
    map!(
        plot.attributes,
        [:times, :values, :groups, :names, :quantity, :colors],
        [:time_unit, :points, :point_colors],
    ) do times, values, groups, names, quantity, colors
        series = _series_matrix(values)
        _check_series(times, series, groups, names)
        _check_quantity(quantity)
        groups = something(groups, 1:size(series, 1))
        unit = _time_unit(maximum(times; init=0.0))
        lines = _series_lines(times, series, groups, quantity, unit.factor, _STYLE.columns)
        points = [Makie.Point2f(x, y) for (x, y) in zip(lines.x, lines.y)]
        sizes = _group_sizes(groups)
        point_colors = [_group_color(colors, group, sizes[group]) for group in lines.group]
        return unit, points, point_colors
    end
    Makie.lines!(plot, plot.points; color=plot.point_colors, linewidth=plot.linewidth)
    return plot
end

"""
    _group_sizes(groups) -> Vector{Int}

Return how many series each group holds, by group number.
"""
function _group_sizes(groups)
    sizes = zeros(Int, maximum(groups; init=0))
    for group in groups
        sizes[group] += 1
    end
    return sizes
end

"""
    _group_color(colors, group::Integer, size::Integer) -> Makie.RGBAf

Return the colour of the lines of `group`, which holds `size` series: the group's turn in
`colors`, faint for a group of more lines than the style's crowded group.
"""
function _group_color(colors, group::Integer, size::Integer)
    color = Makie.to_color(colors[mod1(group, length(colors))])
    size > _STYLE.crowded_group || return Makie.RGBAf(color)
    return Makie.RGBAf(Makie.RGBf(color), _STYLE.crowded_alpha)
end

"""
    _decorate!(axis, plot::TimePlot, legend)

Label the axes of `axis` that have no label, the time with its unit and the values with
their quantity, and add the legend naming the groups of `plot` where `legend` asks for it,
or, where it is `nothing`, where there are no more groups than the style shows a legend for.
"""
function _decorate!(axis, plot::TimePlot, legend)
    unit = Makie.to_value(plot.time_unit)
    isempty(axis.xlabel[]) && (axis.xlabel = "Time ($(unit.unit))")
    quantity = Makie.to_value(plot.quantity)
    isempty(axis.ylabel[]) &&
        quantity !== nothing &&
        (axis.ylabel = "$(quantity.label) ($(quantity.unit))")
    groups = Makie.to_value(plot.groups)
    count = if groups === nothing
        size(_series_matrix(Makie.to_value(plot.values)), 1)
    else
        maximum(groups; init=0)
    end
    something(legend, count <= _STYLE.legend_max_entries) || return nothing
    names = something(Makie.to_value(plot.names), ["Series $group" for group in 1:count])
    colors = Makie.to_value(plot.colors)
    elements = [
        Makie.LineElement(; color=_group_color(colors, group, 1), linewidth=2) for
        group in 1:count
    ]
    Makie.axislegend(axis, elements, names[1:count]; position=:rb)
    return nothing
end

function timeplot!(
    axis::Makie.Axis,
    times::AbstractVector{<:Real},
    values::AbstractVecOrMat{<:Real};
    legend::Union{Bool,Nothing}=nothing,
    kwargs...,
)
    plot = Makie.plot!(axis, TimePlot((times, values), Dict{Symbol,Any}(kwargs)))
    _decorate!(axis, plot, legend)
    return plot
end

function timeplot!(
    axis::Makie.Axis,
    run::Union{ChipRun,AbstractSimulationRecord},
    selection;
    quantity=TEMPERATURE,
    kwargs...,
)
    (; times, values, groups, names) = _run_series(run, selection)
    return timeplot!(axis, times, values; groups, names, quantity, kwargs...)
end

function timeplot(
    times::AbstractVector{<:Real},
    values::AbstractVecOrMat{<:Real};
    figure=(;),
    axis=(;),
    kwargs...,
)
    return _timeplot_figure(figure, axis, times, values; kwargs...)
end

function timeplot(
    run::Union{ChipRun,AbstractSimulationRecord}, selection; figure=(;), axis=(;), kwargs...
)
    return _timeplot_figure(figure, axis, run, selection; kwargs...)
end

function timeplot(position::Makie.GridPosition, args...; axis=(;), kwargs...)
    ax = Makie.Axis(position; axis...)
    return Makie.AxisPlot(ax, timeplot!(ax, args...; kwargs...))
end

"""
    _timeplot_figure(figure, axis, args...; kwargs...) -> Makie.FigureAxisPlot

Make a figure with the attributes `figure`, an axis in its first cell with the attributes
`axis`, and draw `timeplot!` there with `args` and `kwargs`.
"""
function _timeplot_figure(figure, axis, args...; kwargs...)
    fig = Makie.Figure(; figure...)
    ax = Makie.Axis(fig[1, 1]; axis...)
    return Makie.FigureAxisPlot(fig, ax, timeplot!(ax, args...; kwargs...))
end
