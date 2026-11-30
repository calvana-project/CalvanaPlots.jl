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

- a *Tile*'s number, a group of one, named `Tile 5`;
- a path, `"/GPU/SM0"`, or a domain, a group of every *Tile* it holds, in one colour, named
  by it;
- a vector of these, one group each: `[3, 5, 8]`, `["/GPU/SM0", "/GPU/SM1"]`.

The values are the *Tiles*' temperatures, given in kelvin and shown in °C, as `quantity`
defaults to [`TEMPERATURE`](@ref) here, from the run's start: a `ChipRun` at time 0 and its
initial temperature, a record where its call began. A path or a domain needs the chip's
catalog, which a `ChipRun` holds and a record does not.

# From numbers

`times` are in s, ascending and finite. `values` is one series as a vector, or several as
the rows of a matrix, one column per time, as the engine lays out *Tiles* × *Steps*.
`groups` holds one group number per series, from 1, and `names` one name per group; left
out, each series is a group of its own, named `Series 1`, `Series 2`, … across the axis.

# What is drawn

- The time axis is in `time_unit`, one of `"ns"`, `"µs"`, `"ms"`, `"s"`, `"min"` and
  `"h"`; left out, the one that reads best for the times. It is labelled with it, and the
  value axis with `quantity` and its unit, where one is given; the values are converted
  into that unit.
- Each group takes one colour of `colors` in turn. A group of more than
  $(_STYLE.crowded_group) lines draws them faint, so that they read as one band.
- A `NaN` value leaves a gap in its line.
- A series of more than $(4 * _STYLE.columns) points is downsampled before it is drawn,
  keeping, in each of $(_STYLE.columns) equal slices of the time span, the first, last,
  smallest and largest point, so that no peak is lost. Zooming in shows no more than that.
- The legend stands to the right of the axis, one for every `timeplot` in it, and names
  the groups of each whose `legend` asks for it: by default, a plot of
  $(_STYLE.legend_max_entries) groups or fewer. An axis `timeplot` makes has a layout of
  its own, which keeps the legend within the cell asked for; beside an axis of the
  caller's, whatever is to its right moves one column further. It is made with the plot:
  setting `legend` later changes nothing. An axis label already set is left as it is.
- `timeplot!` into an axis that holds a `timeplot` already draws in the time unit there,
  warning where `time_unit` names another, and its groups take the colours after those
  already used. Values of another quantity get a second value axis, on the right, with the
  same time; values with no quantity are drawn as given, on the left.
- `figure` and `axis` hold attributes for the figure and the axis `timeplot` makes, as in
  Makie's own plotting functions: `axis=(; title="Die")`.

# Errors

- `DimensionMismatch` for `values` with not one column per time, and for `groups` with not
  one number per series.
- `ArgumentError` for a time that is `NaN` or infinite, a group number below 1, `names` too
  few for the groups, a `quantity` that is not a [`Quantity`](@ref), a third quantity in
  one axis, a `time_unit` not in the list above, a `legend` neither `true`, `false` nor
  `nothing`, an empty selection, a *Tile* number the chip does not hold, and a path or
  domain given with a record.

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
            time_unit=Makie.to_value(plot.time_unit),
            legend=Makie.to_value(plot.legend),
        ),
    )
    map!(
        plot.attributes,
        [:times, :values, :groups, :names, :quantity, :colors, :time_unit],
        [:shown_time_unit, :points, :point_colors],
    ) do times, values, groups, names, quantity, colors, time_unit
        series = _series_matrix(values)
        _check_series(times, series, groups, names)
        _check_quantity(quantity)
        groups = something(groups, 1:size(series, 1))
        unit = _shown_time_unit(time_unit, times)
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
    legend = get(given, :legend, nothing)
    legend isa Union{Bool,Nothing} ||
        throw(ArgumentError("legend is $(repr(legend)); expected true, false or nothing"))
    _shown_time_unit(get(given, :time_unit, nothing), times)
    return nothing
end

"""
    _shown_time_unit(time_unit, times) -> @NamedTuple{unit::String, factor::Float64}

Return the unit the time axis is in: the one named `time_unit`, a string or a `Symbol`, or,
where it is `nothing`, the one that reads best for `times`, in s. Throws `ArgumentError` for
a `time_unit` of any other kind, or naming no unit.
"""
function _shown_time_unit(time_unit::Union{AbstractString,Symbol}, times)
    return _named_time_unit(String(time_unit))
end
_shown_time_unit(::Nothing, times) = _time_unit(maximum(times; init=0.0))
function _shown_time_unit(time_unit, times)
    return throw(
        ArgumentError("time_unit is $(repr(time_unit)); expected a name such as \"ms\"")
    )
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
values with their quantity and its unit, where `plot` has one.
"""
function _label_axes!(axis, plot::TimePlot)
    unit = Makie.to_value(plot.shown_time_unit)
    isempty(axis.xlabel[]) && (axis.xlabel = "Time ($(unit.unit))")
    quantity = Makie.to_value(plot.quantity)
    isempty(axis.ylabel[]) &&
        quantity !== nothing &&
        (axis.ylabel = "$(quantity.label) ($(quantity.unit))")
    return nothing
end

"""
    _cell(axis) -> @NamedTuple{layout::Makie.GridLayout, rows, cols}

Return the layout `axis` is placed in and the rows and columns it spans there.
"""
function _cell(axis)
    content = Makie.GridLayoutBase.gridcontent(axis)
    layout = content.parent
    # An axis made in a figure always has a layout; the parent is `nothing` only for a
    # block taken out of one.
    layout isa Makie.GridLayout || throw(AssertionError("an axis in a figure has a layout"))
    return (; layout, rows=content.span.rows, cols=content.span.cols)
end

"""
    _axes_of(axis) -> Vector{Makie.Axis}

Return the axes that share the cell of `axis`, `axis` among them: it and the second value
axis on its right, where there is one.
"""
function _axes_of(axis)
    (; layout, rows, cols) = _cell(axis)
    return [block for block in Makie.contents(layout[rows, cols]) if block isa Makie.Axis]
end

"""
    _timeplots(axis) -> Vector{TimePlot}

Return every `timeplot` drawn in `axis` and in the axes sharing its cell, in the order of
the axes, then in the order drawn, those within another figure's plot, such as a
`groupplot`'s lines, among them.
"""
_timeplots(axis) = [plot for ax in _axes_of(axis) for plot in _timeplots_in(ax)]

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

"""
    _quantity_of(axis) -> Union{Quantity,Nothing}

Return the quantity the values of `axis` are shown as: that of its first `timeplot` with
one, and `nothing` where none has one.
"""
function _quantity_of(axis)
    for plot in _timeplots_in(axis)
        quantity = Makie.to_value(plot.quantity)
        quantity === nothing || return quantity
    end
    return nothing
end

"""
    _value_axis(axis, quantity) -> Makie.Axis

Return the axis values of `quantity` are drawn in, among those sharing the cell of `axis`:
`axis` itself where it shows no quantity or this one, or where `quantity` is `nothing`;
otherwise the second value axis, on the right, which is made for the first other quantity.

Throws `ArgumentError` for a third quantity, since an axis shows two at most.
"""
function _value_axis(axis, quantity)
    shown = _quantity_of(axis)
    (quantity === nothing || shown === nothing || shown == quantity) && return axis
    others = [ax for ax in _axes_of(axis) if ax !== axis]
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
    _legend!(axis)

Make the one legend of `axis`, in the cell to its right, naming the groups of every
`timeplot` in it and in the axis sharing its cell whose `legend` asks for one: where it is
`nothing`, a plot of no more groups than the style shows a legend for. With none to name,
there is no legend. The legend made for `axis` before is replaced; anything else in that
cell, a legend of the caller's among it, is moved one column right, to make room. Groups
with no name given are named `Series 1`, `Series 2`, … across the axis.
"""
function _legend!(axis)
    old = pop!(_LEGENDS, axis, nothing)
    old === nothing || delete!(old)
    elements, names = Makie.LineElement[], String[]
    unnamed = 0
    for plot in _timeplots(axis)
        count = _group_count(plot)
        given = Makie.to_value(plot.names)
        given === nothing && (unnamed += count)
        legend = Makie.to_value(plot.legend)
        something(legend, count <= _STYLE.legend_max_entries) || continue
        colors = Makie.to_value(plot.colors)
        for group in 1:count
            color = _group_color(colors, group, 1)
            push!(elements, Makie.LineElement(; color, linewidth=_STYLE.legend_line_width))
            name = if given === nothing
                "Series $(unnamed - count + group)"
            else
                string(given[group])
            end
            push!(names, name)
        end
    end
    isempty(names) || (_LEGENDS[axis] = Makie.Legend(_legend_cell(axis), elements, names))
    return nothing
end

"""
    _LEGENDS

The legend `timeplot` made for each axis, so that a later call replaces it and leaves any
other legend alone.
"""
const _LEGENDS = WeakKeyDict{Makie.Axis,Makie.Legend}()

"""
    _legend_cell(axis) -> Makie.GridPosition

Return the cell to the right of `axis` in its layout, after inserting a column there where
anything stands in that cell, whatever its span.
"""
function _legend_cell(axis)
    (; layout, rows, cols) = _cell(axis)
    column = last(cols) + 1
    occupied = any(Makie.contents(layout)) do block
        span = Makie.GridLayoutBase.gridcontent(block).span
        return column in span.cols && !isdisjoint(span.rows, rows)
    end
    occupied && Makie.GridLayoutBase.insertcols!(layout, column, 1)
    return layout[rows, column]
end

function timeplot!(
    axis::Makie.Axis,
    times::AbstractVector{<:Real},
    values::AbstractVecOrMat{<:Real};
    kwargs...,
)
    attributes = Dict{Symbol,Any}(kwargs)
    # Checked before anything is made, so that a call refused leaves the figure as it was.
    _check_timeplot(times, values, NamedTuple(attributes))
    return _plot_series!(axis, TimePlot, times, values, attributes)
end

"""
    _plot_series!(axis, P, times, values, attributes::Dict{Symbol,Any};
                  shift_colors=true) -> P

Draw a plot of type `P`, a [`timeplot`](@ref) or a figure that holds one, into `axis` with
`attributes`: in the axis's time unit, and, where `shift_colors` is set, after the colours its
earlier lines used, where it holds some; on a second value axis for a second quantity; then
label the axes and gather the legend. Return the plot. A figure whose colours each mean one
group, as a lead's do, leaves `shift_colors` unset.
"""
function _plot_series!(
    axis, P, times, values, attributes::Dict{Symbol,Any}; shift_colors::Bool=true
)
    earlier = _timeplots(axis)
    if !isempty(earlier)
        # Joining an axis that holds a timeplot: its time unit, and the colours after those
        # its groups used, so that the new lines neither rescale nor repeat a colour.
        unit = Makie.to_value(first(earlier).shown_time_unit).unit
        given = get(attributes, :time_unit, nothing)
        given === nothing ||
            _shown_time_unit(given, times).unit == unit ||
            @warn "the axis's time is in $unit; drawing in $unit, not $(repr(given))"
        attributes[:time_unit] = unit
        if shift_colors
            used = sum(_group_count, earlier)
            colors = collect(get(_group_colors, attributes, :colors))
            attributes[:colors] = circshift(colors, -used)
        end
    end
    target = _value_axis(axis, get(attributes, :quantity, nothing))
    plot = Makie.plot!(target, P((times, values), attributes))
    _label_axes!(target, only(_held_timeplots(plot)))
    _legend!(axis)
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
    return _series_figure(timeplot!, figure, axis, times, values; kwargs...)
end

function timeplot(
    run::Union{ChipRun,AbstractSimulationRecord}, selection; figure=(;), axis=(;), kwargs...
)
    return _series_figure(timeplot!, figure, axis, run, selection; kwargs...)
end

function timeplot(position::Makie.GridPosition, args...; axis=(;), kwargs...)
    ax = _timeplot_axis(position, axis)
    return Makie.AxisPlot(ax, timeplot!(ax, args...; kwargs...))
end

"""
    _timeplot_axis(position, attributes) -> Makie.Axis

Make an axis with `attributes` in a layout of its own at `position`, so that its legend, to
its right, stays within the cell asked for.
"""
function _timeplot_axis(position, attributes)
    return Makie.Axis(Makie.GridLayout(position)[1, 1]; attributes...)
end

"""
    _series_figure(draw!, figure, axis, args...; kwargs...) -> Makie.FigureAxisPlot

Make a figure with the attributes `figure`, an axis in its first cell with the attributes
`axis`, in a layout of its own so that its legend stays beside it, and draw there with
`draw!(axis, args...; kwargs...)`, `timeplot!` or a figure drawn as one.
"""
function _series_figure(draw!, figure, axis, args...; kwargs...)
    fig = Makie.Figure(; figure...)
    ax = _timeplot_axis(fig[1, 1], axis)
    return Makie.FigureAxisPlot(fig, ax, draw!(ax, args...; kwargs...))
end
