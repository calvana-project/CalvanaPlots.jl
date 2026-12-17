# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# A metric over time, drawn by Makie from what `_series_lines` computes; the methods that
# take a run gather its series, and every form fits the axis it joins, labels it, gives a
# second quantity a value axis of its own and keeps one legend beside it.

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

- a *Tile*'s number, a group of one, named by its *Leaf*, its *Layer* and its number,
  `/GPU/SM0 on DIE (Tile 5)`, or `Tile 5` where the chip's catalog is not at hand;
- a path, `"/GPU/SM0"`, or a domain, a group of every *Tile* it holds, in one colour, named
  by it;
- a vector of these, one group each: `[3, 5, 8]`, `["/GPU/SM0", "/GPU/SM1"]`.

The values are the *Tiles*' temperatures, as `quantity` defaults to [`TEMPERATURE`](@ref)
here, in the figure's units, from the run's start: a `ChipRun` at time 0 and its initial
temperature, a record where its call began. A path or a domain needs the chip's
catalog, which a `ChipRun` holds and a record does not.

# From numbers

`times` are in s, ascending and finite. `values` is one series as a vector, or several as
the rows of a matrix, one column per time, as the engine lays out *Tiles* × *Steps*, in the
figure's units of `quantity`.
`groups` holds one group number per series, from 1, and `names` one name per group; left
out, each series is a group of its own, named `Series 1`, `Series 2`, … across the axis.

# What is drawn

- The figure works in `units`, as [`Quantity`](@ref) says: `:plot`, the default, a
  temperature in °C, or `:engine`, in K; left out by `timeplot!` in an axis that holds
  plots already, theirs. Its values are in that unit of `quantity`, and the value axis is
  labelled with `quantity` and that unit, where one is given. Units named and other than
  the axis's draw on a second value axis, as a second quantity does.
- The time axis is in `time_unit`, one of `"ns"`, `"µs"` (or `"us"`), `"ms"`, `"s"`,
  `"min"` and `"h"`; left out, the one that reads best for the times. It is labelled with
  it.
- Each group takes one colour of `colors` in turn. A group of more than
  $(_STYLE.crowded_group) lines draws them faint, so that they read as one band.
- A `NaN` value leaves a gap in its line.
- A series of more than $(4 * _STYLE.columns) points is downsampled before it is drawn,
  keeping, in each of $(_STYLE.columns) equal slices of the time span, the first, last,
  smallest and largest point, so that no peak is lost. Zooming in shows no more than that.
- The legend, one for every `timeplot` in the axis, names the groups of each whose
  `legend` asks for it: by default, a plot of $(_STYLE.legend_max_entries) groups or
  fewer. It stands to the right of the axis, within the cell the axis is in, so that axes
  stacked in one column of a figure keep one width; a legend of more than
  $(_STYLE.legend_max_entries) entries stands below the axis, across, in as many rows as
  the axis's width needs. It is made with the plot: setting `legend` later changes nothing.
  `timeplot!` into an axis a figure made adds its groups to the key there, beside what the
  other figures in the axis show, and into an axis of the caller's draws no legend. An axis
  label already set is left as it is.
- `timeplot!` into an axis that draws time already, a `timeplot` or a
  [`laneplot`](@ref), draws in the time unit there, warning where `time_unit` names
  another, and its groups take the colours after those a `timeplot` there used. Values of
  another quantity, or of the same in other units, get a second value axis, on the right,
  with the same time; values with no quantity are drawn as given, on the left.
- `figure` and `axis` hold attributes for the figure and the axis `timeplot` makes, as in
  Makie's own plotting functions: `axis=(; title="Die")`.

# Errors

- `DimensionMismatch` for `values` with not one column per time, and for `groups` with not
  one number per series.
- `ArgumentError` for a time that is `NaN` or infinite, a group number below 1, `names` too
  few for the groups, a `quantity` that is not a [`Quantity`](@ref), a third quantity in one
  axis, `units` neither `:plot` nor `:engine`, a `time_unit` not in the list above, a
  `legend` neither `true`, `false` nor `nothing`, an empty selection, a *Tile* number the
  chip does not hold, and a path or domain given with a record.

# Examples
```jldoctest
julia> figure, axis, plot = timeplot(
           [0.001, 0.002, 0.003], [45.0 55.0 65.0]; quantity=CalvanaPlots.TEMPERATURE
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
    "The units the values are in and shown in: `:plot`, the quantity's unit, or `:engine`."
    units = :plot
    "The colours the groups take in turn."
    colors = _group_colors()
    "The unit of the time axis, such as `\"ms\"`; left out, the one that reads best."
    time_unit = nothing
    "Whether the legend names this plot's groups; left out, where they are few enough."
    legend = nothing
    "The width of a line."
    linewidth = _STYLE.line_width
end

function Makie.plot!(plot::TimePlot)
    # The compute graph wraps what it throws in an exception of its own, so the values given
    # are checked here first, to fail in the call that gave them with the errors the
    # docstring names; a value set later is checked again where the graph resolves it.
    _check_timeplot(
        Makie.to_value(plot.times),
        Makie.to_value(plot.values),
        (;
            groups=Makie.to_value(plot.groups),
            names=Makie.to_value(plot.names),
            quantity=Makie.to_value(plot.quantity),
            units=Makie.to_value(plot.units),
            time_unit=Makie.to_value(plot.time_unit),
            legend=Makie.to_value(plot.legend),
        ),
    )
    map!(
        plot.attributes,
        [:times, :values, :groups, :names, :quantity, :units, :colors, :time_unit],
        [:shown_time_unit, :points, :point_colors],
    ) do times, values, groups, names, quantity, units, colors, time_unit
        series = _series_matrix(values)
        _check_series(times, series, groups, names)
        _check_quantity(quantity)
        _check_units(units)
        groups = something(groups, 1:size(series, 1))
        unit = _shown_time_unit(time_unit, times)
        lines = _series_lines(times, series, groups, unit.factor, _STYLE.columns)
        points = [Makie.Point2f(x, y) for (x, y) in zip(lines.x, lines.y)]
        sizes = _group_sizes(groups)
        point_colors = [_line_color(colors, group, sizes[group]) for group in lines.group]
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
    _line_color(colors, group::Integer, size::Integer) -> Makie.RGBAf

Return the colour of the lines of `group`, which holds `size` series: the group's colour,
its turn in `colors`, faint for a group of more lines than the style's crowded group.
"""
function _line_color(colors, group::Integer, size::Integer)
    color = _group_color(colors, group)
    size > _STYLE.crowded_group || return Makie.RGBAf(color)
    return Makie.RGBAf(Makie.RGBf(color), _STYLE.crowded_alpha)
end

"""
    _check_timeplot(times, values, given)

Throw the error each value in `given` would raise when drawn, so that a wrong value fails in
the call that gave it, before anything is made: `given` holds what a `timeplot` takes beside
`times` and `values`, each `nothing` where left out.
"""
function _check_timeplot(times, values, given)
    _check_series(
        times,
        _series_matrix(values),
        get(given, :groups, nothing),
        get(given, :names, nothing),
    )
    _check_quantity(get(given, :quantity, nothing))
    _check_units(get(given, :units, :plot))
    _check_legend(get(given, :legend, nothing))
    _shown_time_unit(get(given, :time_unit, nothing), times)
    return nothing
end

"""
    _group_count(plot::TimePlot) -> Int

Return how many groups `plot` draws: its highest group number, or, with no `groups`, one
per series.
"""
function _group_count(plot::TimePlot)
    groups = Makie.to_value(plot.groups)
    groups === nothing || return maximum(groups; init=0)
    return size(_series_matrix(Makie.to_value(plot.values)), 1)
end

"""
    _label_axes!(axis, plot::TimePlot)

Label the axes of `axis` that have no label: the time with the unit `plot` draws it in, the
values with their quantity and its unit in `plot`'s units, where `plot` has one.
"""
function _label_axes!(axis, plot::TimePlot)
    _label_if_empty!(axis, :xlabel, _time_label(Makie.to_value(plot.shown_time_unit).unit))
    _label_if_empty!(axis, :ylabel, _axis_label(_shown_quantity(plot)))
    return nothing
end

"""
    _timeplots(axis) -> Vector{TimePlot}

Return every `timeplot` drawn in `axis` and in the axes sharing its cell, in the order of
the axes, then in the order drawn, those within another figure's plot, such as a
`groupplot`'s lines, among them.
"""
_timeplots(axis) = [plot for ax in _axes_in_cell(axis) for plot in _timeplots_in(ax)]

"""
    _timeplots_in(axis) -> Vector{TimePlot}

Return the `timeplot`s drawn in `axis` alone, in the order drawn, each plot answering for
those it holds through [`_held_timeplots`](@ref).
"""
_timeplots_in(axis) = [held for plot in axis.scene.plots for held in _held_timeplots(plot)]

"""
    _held_timeplots(plot) -> Vector{TimePlot}

Return the `timeplot`s `plot` is or holds: itself for a `timeplot`, none for another plot.
A figure that draws its lines as a `timeplot` adds a method returning them.
"""
_held_timeplots(plot::TimePlot) = [plot]
_held_timeplots(_) = TimePlot[]

_drawn_time_unit(plot::TimePlot) = Makie.to_value(plot.shown_time_unit).unit

"""
    _quantity_of(axis) -> Union{Quantity,Nothing}

Return the quantity the values of `axis` are shown as, in their units: that of its first
`timeplot` with one, and `nothing` where none has one.
"""
function _quantity_of(axis)
    for plot in _timeplots_in(axis)
        quantity = _shown_quantity(plot)
        quantity === nothing || return quantity
    end
    return nothing
end

"""
    _value_axis(axis, quantity) -> Makie.Axis

Return the axis values of `quantity`, in the units it is shown in, are drawn in, among
those sharing the cell of `axis`: `axis` itself where it shows no quantity or this one in
the same units, or where `quantity` is `nothing`; otherwise the second value axis, on the
right, which is made for the first other quantity.

Throws `ArgumentError` for a third quantity, since an axis shows two at most.
"""
function _value_axis(axis, quantity)
    shown = _quantity_of(axis)
    (quantity === nothing || shown === nothing || shown == quantity) && return axis
    others = [ax for ax in _axes_in_cell(axis) if ax !== axis]
    for other in others
        _quantity_of(other) == quantity && return other
    end
    isempty(others) || throw(
        ArgumentError(
            "an axis shows two quantities at most, $(shown.label) on the left and " *
            "$(something(_quantity_of(first(others)), quantity).label) on the right; " *
            "$(quantity.label) needs an axis of its own",
        ),
    )
    return _right_axis(axis)
end

"""
    _right_axis(axis) -> Makie.Axis

Make a second value axis in the cell of `axis`, its values on the right and its time linked
to that of `axis`, and return it.
"""
function _right_axis(axis)
    (; layout, rows, cols) = _cell(axis)
    right = Makie.Axis(layout[rows, cols]; yaxisposition=:right, ygridvisible=false)
    Makie.hidespines!(right)
    Makie.hidexdecorations!(right)
    Makie.linkxaxes!(axis, right)
    return right
end

"""
    _add_to_key!(parts, plot::TimePlot, axis)

Add to the key of `axis` the groups of `plot`, each by a line of its colour, where its
`legend` asks for them, as [`_shows_legend`](@ref) decides for its count of groups. Groups
with no name given are named `Series 1`, `Series 2`, … across the axis.
"""
function _add_to_key!(parts, plot::TimePlot, axis)
    count = _group_count(plot)
    given = Makie.to_value(plot.names)
    before = parts.unnamed[]
    given === nothing && (parts.unnamed[] += count)
    _shows_legend(Makie.to_value(plot.legend), count) || return nothing
    colors = Makie.to_value(plot.colors)
    for group in 1:count
        color = _group_color(colors, group)
        push!(
            parts.elements, Makie.LineElement(; color, linewidth=_STYLE.legend_line_width)
        )
        push!(
            parts.labels,
            given === nothing ? "Series $(before + group)" : string(given[group]),
        )
    end
    return nothing
end

function timeplot!(
    axis::Makie.Axis,
    times::AbstractVector{<:Real},
    values::AbstractVecOrMat{<:Real};
    kwargs...,
)
    attributes = Dict{Symbol,Any}(kwargs)
    attributes[:units] = _joined_units(axis, get(attributes, :units, nothing))
    # Checked before anything is made, so that a call refused leaves the figure as it was.
    _check_timeplot(times, values, NamedTuple(attributes))
    return _plot_series!(axis, TimePlot, times, values, attributes)
end

"""
    _plot_series!(axis, P, times, values, attributes::Dict{Symbol,Any};
                  shift_colors=true) -> P

Draw a plot of type `P`, a [`timeplot`](@ref) or a figure that holds one, into `axis` with
`attributes`: in the axis's time unit, and, where `shift_colors` is set, after the colours
its earlier lines used, where it holds some; on a second value axis for a second quantity;
then label the axes, and gather the legend where a figure made the axis with its key.
Return the plot. A figure whose colours each mean one group, as a lead's do, leaves
`shift_colors` unset.
"""
function _plot_series!(
    axis, P, times, values, attributes::Dict{Symbol,Any}; shift_colors::Bool=true
)
    # Joining an axis that draws time already, its unit, so that the new lines do not
    # rescale it; joining one that holds a timeplot, the colours after those its groups
    # used, so that they do not repeat a colour.
    if _axis_time_unit(axis) !== nothing
        given = get(attributes, :time_unit, nothing)
        attributes[:time_unit] = _joined_time_unit(axis, given, times).unit
    end
    earlier = _timeplots(axis)
    if shift_colors && !isempty(earlier)
        used = sum(_group_count, earlier)
        colors = collect(get(_group_colors, attributes, :colors))
        attributes[:colors] = circshift(colors, -used)
    end
    shown = _in_units(get(attributes, :quantity, nothing), get(attributes, :units, :plot))
    target = _value_axis(axis, shown)
    plot = Makie.plot!(target, P((times, values), attributes))
    _label_axes!(target, only(_held_timeplots(plot)))
    _keyed(axis) && _refresh_key!(axis)
    return plot
end

function timeplot!(
    axis::Makie.Axis,
    run::Union{ChipRun,AbstractSimulationRecord},
    selection;
    quantity=TEMPERATURE,
    units=nothing,
    kwargs...,
)
    units = _joined_units(axis, units)
    (; times, values, groups, names) = _run_series(run, selection)
    _to_shown_unit!(vec(values), _in_units(quantity, units))
    return timeplot!(axis, times, values; groups, names, quantity, units, kwargs...)
end

function timeplot(
    times::AbstractVector{<:Real}, values::AbstractVecOrMat{<:Real}; figure=(;), kwargs...
)
    return _figure_form(_series_in!, figure, timeplot!, times, values; kwargs...)
end

function timeplot(
    run::Union{ChipRun,AbstractSimulationRecord}, selection; figure=(;), kwargs...
)
    return _figure_form(_series_in!, figure, timeplot!, run, selection; kwargs...)
end

function timeplot(position::Makie.GridPosition, args...; kwargs...)
    return _position_form(_series_in!, position, timeplot!, args...; kwargs...)
end

"""
    _series_in!(position, draw!, args...; axis=(;), kwargs...) -> Tuple

Make an axis with the attributes `axis` at `position`, draw there with
`draw!(axis, args...; kwargs...)`, `timeplot!` or a figure drawn as one, and its key, and
return the axis and the plot.
"""
function _series_in!(position, draw!, args...; axis=(;), kwargs...)
    ax = Makie.Axis(position; axis...)
    plot = draw!(ax, args...; kwargs...)
    _refresh_key!(ax)
    return ax, plot
end
