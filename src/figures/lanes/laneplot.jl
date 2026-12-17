# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# Lanes of intervals over time, one row each, a bar per interval coloured by what it is, and
# a value shaded behind, drawn by Makie from what `data/lanes/` and `data/common/` compute.

"""
    laneplot(lanes, starts, stops, categories; category_colors=nothing, background=nothing,
             background_range=:fixed, quantity=nothing, merge=true, priority=(),
             time_unit=nothing, <keyword arguments>)
    laneplot(edges, states::AbstractMatrix; lanes=nothing, <keyword arguments>)
    laneplot(edges, lines::AbstractMatrix; limits, lanes=nothing, quantity=nothing,
             gate=nothing, band=nothing, conventions=(;), background=true,
             <keyword arguments>)
    laneplot(run::ChipRun, :leader[, selection]; quantity=TEMPERATURE, units=:plot,
             reduction=nothing, <keyword arguments>)
    laneplot(run::ChipRun[, selection]; limits, quantity=TEMPERATURE, units=:plot,
             reduction=nothing, gate=nothing, band=nothing, conventions=(;),
             background=true, <keyword arguments>)
    laneplot(position::GridPosition, args...; <keyword arguments>)
    laneplot!(axis, args...; <keyword arguments>)

Draw lanes over time, one row per lane, its name on the left, and a bar for each interval
from its start to its stop, coloured by what it is. `laneplot` returns the figure, the axis
and the plot, with its key to the right; given a `position`, such as `figure[1, 2]`, it
draws there and returns the axis and the plot; `laneplot!` draws into an existing axis,
below any lanes already there, and returns the plot: into an axis a figure made, it adds
to the key there; beside an axis of the caller's, it draws none. No text is drawn over the
lanes.

# The forms

- **Intervals**: `lanes`, `starts`, `stops` and `categories` hold one interval per index,
  its lane's name, its start and stop in seconds, and what it is, as the columns of a
  table: `laneplot(h.core, h.start, h.stop, h.task)`. The lanes are drawn in the order
  their names first appear, top first. A category of `nothing` or `missing` draws nothing,
  and so does an instant, an interval whose start is its stop. A lane's intervals are
  taken not to overlap.
- **A state at every *Step***: `states` holds one row per lane and one column per *Step*,
  each *Step* `k` from `edges[k]` to `edges[k + 1]`, in seconds; it is cut into intervals
  where a lane's state changes, a state of `nothing` or `missing` leaving a gap. `lanes`
  names the rows, `Lane 1`, `Lane 2`, … where none are given.
- **Lines against their limits**: given `limits`, the rows of a matrix of numbers are lines,
  each a value at the end of each *Step* as above, drawn as a run against its limits below
  is; `limits` names the rows by `lanes`, `Dict("GPU" => (peak=95,))`, and the values are
  taken in the figure's units.
- **The leader of a run**: one lane, `leader`, a bar per stretch of *Steps* in which one
  group holds the worst value, the one [`leadplot`](@ref) finds, its groups as
  [`groupplot`](@ref) takes `selection` and reduces each group, the run's start left out.
- **A run against its limits**: a lane for each group with a limit, a bar for each of its
  excursions over its `:peak` limit, its line reduced as `groupplot` reduces it. `limits`
  are given as [`rankplot`](@ref) takes them, by name or path, `Dict("/GPU" => (peak=95,))`,
  in the figure's units. For a quantity worse lower, such as a margin, the limit is a floor,
  given as `:trough`, `Dict("GPU" => (trough=5,))`, and an excursion goes below it. An
  excursion begins when the line goes over its limit and ends only once it is back a `gate`
  inside it, so a line wobbling at its limit makes one bar, not one per wobble.
  `plot.totals[]` holds, for each lane, a row of what a sign-off quotes: `count`, the
  excursions; `time_over`, the time over the limit in all; `rise`, the fastest time from
  standing `band` inside the limit to crossing it, `NaN` where none was measured; the times
  in seconds.

# Units

The figure works in `units`, as [`Quantity`](@ref) says: `:plot`, the default, a
temperature in °C, or `:engine`, in K; left out by `laneplot!` in an axis that holds plots
already, theirs. Every number given of `quantity`, the lines, the
`background`, the `limits`, `gate` and `band`, is in that unit, and the colour bar is
labelled with it; a run's values are converted into it before they are reduced.

# Excursions

- `gate` and `band` are distances inside the limit, in the figure's units. Left out, they
  are the quantity's in the style: 3 K and 10 K for a temperature, in any unit it is shown
  in, and 2 % and 10 % of the limit for a power. Any other quantity, and plain numbers, have
  none, and must be given both.
- `conventions` changes how the count treats the run's edges and the limit:
  `strict=true`, over is strictly beyond the limit; `armed_at_start=true`, a line starting
  just inside the limit has its first crossing counted; `count_start_over=true`, a line
  already over at the start is an excursion; `count_open_end=true`, an excursion still open
  at the end is counted.

# What is drawn

- The time axis is in `time_unit`, as [`timeplot`](@ref) takes it, the one that reads best
  for the times where none is given. Into an axis that draws time already, a `timeplot` or
  lanes, the lanes take its unit, with a warning where `time_unit` names another, so that
  they share its time axis.
- A category takes the group colours in turn, in the order it first appears, the same on
  every lane, and is named in the legend while it has a bar drawn; `category_colors`, a
  `Dict` from a category to a colour, changes any. A run's leader takes each group's own
  colour, as `groupplot` gives it. Bars over a limit take the style's colour for a limit
  and have no legend.
- The key stands to the right of the axis: a colour bar of the value behind, titled by its
  `quantity`, where one is drawn, and the legend of the categories, shown while they are
  no more than $(_STYLE.legend_max_entries), or as `legend`, `true` or `false`, decides; a
  legend of more entries than that stands below the axis, across.
- `background`, `(edges, values)` with one row of `values` per lane in the lanes' order, is
  drawn as each lane's ground, in `quantity`'s colours, and the bars are outlined over it;
  `background_range=:fixed` spans the quantity's fixed range in the style, where it has one,
  so that colours compare across figures, `:values` the values' own span; either way, a
  margin's or a difference's colours are kept symmetric about zero, as
  [`tilemap`](@ref)'s are. A `colorrange` given wins, and [`linkcolors!`](@ref) gives
  several plots one range. A run against its limits draws each group's line there unless
  `background=false`, so that a near miss, which makes no bar, still shows.
- Where `merge` is set, a lane is drawn as the screen can show it, about
  $(_STYLE.columns) columns across: wherever two of its changes of state fall less than a
  column apart, each column they touch shows one category, the first of `priority` it
  holds at all, otherwise the one holding it longest, a gap included; every other bar keeps
  its edges. A bar over a limit is never lost: its lanes give `:over` priority. The totals
  are worked out before any merge.

# Errors

- `DimensionMismatch` for intervals' columns of different lengths, `edges` with not one
  more value than `states` or a `background` has columns, `lanes` with not one name per
  row, and a `background` with not one row per lane.
- `ArgumentError` for an interval whose stop is before its start, or whose start or stop is
  not finite; a run's form other than `:leader`; a run with no `limits` and no `:leader`;
  lines against limits that are not numbers; a quantity, or plain numbers, with no gate and
  band in the style where both are not given; a gate or band that is not finite or is
  negative; a convention not among the four; a `quantity` that is not a [`Quantity`](@ref);
  `units` neither `:plot` nor `:engine`; a `time_unit` naming no unit; a `legend` neither
  `true`, `false` nor `nothing`; a `background_range` other than `:fixed` and `:values`; and
  `limits` as `rankplot` refuses them.

# Examples
```jldoctest
julia> using CalvanaPlots

julia> lanes = ["core0", "core0", "core1"];

julia> starts, stops = [0.0, 2.0, 0.5], [2.0, 5.0, 4.0];  # in seconds

julia> figure, axis, plot = laneplot(lanes, starts, stops, ["fft", "gemm", "fft"]);

julia> plot.lanes[]  # top first, in the order they first appear
2-element Vector{String}:
 "core0"
 "core1"
```
"""
Makie.@recipe LanePlot (starts, stops, rows) begin
    "What each interval is, one per interval."
    categories = Any[]
    "The name of each lane, top first."
    lanes = String[]
    "How many lanes of other plots stand above these in the axis."
    first_row = 0
    "Each category in the legend's order, with its colour."
    legend_colors = Pair[]
    "Whether the legend is shown; `nothing`, while it has no more entries than the style's."
    legend = nothing
    "The name of each category in the legend, in the order of `legend_colors`."
    legend_labels = String[]
    "Whether a bar is outlined, over a value behind, rather than filled."
    outlined = false
    "The edges in time of the value behind the lanes, or `nothing` for none."
    background_edges = nothing
    "The value behind the lanes, one row per lane and one column between two edges."
    background_values = nothing
    "The colormap of the value behind."
    colormap = _STYLE.other_quantity.colormap
    "The range the colours span; left automatic, it follows `background_range`."
    colorrange = Makie.automatic
    "`:fixed`, the quantity's fixed range in the style where it has one, or `:values`."
    background_range = :fixed
    "The lowest and highest values of the plots linked by `linkcolors!`, or `nothing`."
    linked_span = nothing
    "The name of the unit the times are shown in."
    time_unit = "s"
    "The `Quantity` of the value behind, or `nothing` for plain numbers."
    quantity = nothing
    "The units the value behind is in and shown in: `:plot` or `:engine`."
    units = :plot
    "What a sign-off quotes of each lane against its limit, one row per lane, or `nothing`."
    totals = nothing
    "The height of a bar, as a share of its lane's."
    barheight = _STYLE.laneplot.bar_height
end

"""
    _color_lanes!(plot::LanePlot)

Register in the compute graph of `plot` how the value behind its lanes is coloured:
`value_span`, the span of its finite values, none where it has none; and
`lane_colorrange`, the range [`_color_range`](@ref) gives in the plot's units, the style's
fixed range for `background_range=:fixed` where the quantity has one, otherwise over
`linked_span`, where [`linkcolors!`](@ref) sets one, or over `value_span`; and its link
group, as [`_keep_link_group!`](@ref) gives it, colouring by values where a value is behind
the lanes, and otherwise by categories, the lanes' own.
"""
function _color_lanes!(plot)
    map!(plot.attributes, [:background_values], :value_span) do values
        values === nothing && return (; low=Inf, high=(-Inf))
        return _value_span(values)
    end
    map!(
        plot.attributes,
        [:value_span, :linked_span, :colorrange, :quantity, :units, :background_range],
        :lane_colorrange,
    ) do own, linked, given, quantity, units, range
        _check_quantity(quantity)
        shown = _in_units(quantity, units)
        given = given isa Makie.Automatic ? nothing : given
        return _color_range(_span(own, linked), given, shown, range === :values)
    end
    behind = Makie.to_value(plot.background_values) !== nothing
    _keep_link_group!(plot, behind ? :values : :categories)
    return nothing
end

"""
    _lane_height(plot::LanePlot, row) -> Int

Return the height lane `row` of `plot` stands at: the first lane of an axis at `-1`, each
lane below one less.
"""
_lane_height(plot, row) = -(Makie.to_value(plot.first_row) + row)

"""
    Makie.plot!(plot::LanePlot)

Draw a [`laneplot`](@ref): the value behind each lane, then each category's bars in one
call.
"""
function Makie.plot!(plot::LanePlot)
    starts, stops, rows = Makie.to_value.((plot.starts, plot.stops, plot.rows))
    categories = Makie.to_value(plot.categories)
    nlanes = length(Makie.to_value(plot.lanes))
    height = Makie.to_value(plot.barheight)
    outlined = Makie.to_value(plot.outlined)
    edges = Makie.to_value(plot.background_edges)
    _color_lanes!(plot)
    if edges !== nothing
        # The heatmap's rows run upwards, the lanes downwards from the first.
        bottom = _lane_height(plot, nlanes)
        cells = permutedims(Makie.to_value(plot.background_values)[end:-1:1, :])
        Makie.heatmap!(
            plot,
            edges,
            (bottom - 0.5):1:(bottom + nlanes - 0.5),
            cells;
            colormap=plot.colormap,
            colorrange=plot.lane_colorrange,
            nan_color=:transparent,
            inspectable=false,
        )
    end
    for (category, color) in Makie.to_value(plot.legend_colors)
        bars = [
            Makie.Rect2f(
                starts[index],
                _lane_height(plot, rows[index]) - height / 2,
                stops[index] - starts[index],
                height,
            ) for index in eachindex(categories) if isequal(categories[index], category)
        ]
        isempty(bars) && continue
        Makie.poly!(
            plot,
            bars;
            color=outlined ? Makie.RGBAf(0, 0, 0, 0) : color,
            strokecolor=color,
            strokewidth=outlined ? _STYLE.laneplot.outline_width : 0,
        )
    end
    return plot
end

function laneplot(
    lanes::AbstractVector,
    starts::AbstractVector{<:Real},
    stops::AbstractVector{<:Real},
    categories::AbstractVector;
    figure=(;),
    kwargs...,
)
    return _figure_form(_lane_in!, figure, lanes, starts, stops, categories; kwargs...)
end

function laneplot(
    edges::AbstractVector{<:Real}, states::AbstractMatrix; figure=(;), kwargs...
)
    return _figure_form(_lane_in!, figure, edges, states; kwargs...)
end

function laneplot(run::ChipRun, args...; figure=(;), kwargs...)
    return _figure_form(_lane_in!, figure, run, args...; kwargs...)
end

function laneplot(position::Makie.GridPosition, args...; kwargs...)
    return _position_form(_lane_in!, position, args...; kwargs...)
end

"""
    laneplot!(axis, lanes, starts, stops, categories; <keyword arguments>)
    laneplot!(axis, edges, states::AbstractMatrix; <keyword arguments>)
    laneplot!(axis, run::ChipRun, :leader[, selection]; <keyword arguments>)
    laneplot!(axis, run::ChipRun[, selection]; limits, <keyword arguments>)

Draw a [`laneplot`](@ref) into `axis`, below any lanes already there, and return the plot.
"""
function laneplot!(
    axis::Makie.Axis,
    lanes::AbstractVector,
    starts::AbstractVector{<:Real},
    stops::AbstractVector{<:Real},
    categories::AbstractVector;
    kwargs...,
)
    length(lanes) == length(starts) == length(stops) == length(categories) || throw(
        DimensionMismatch(
            "$(length(lanes)) lanes, $(length(starts)) starts, $(length(stops)) stops " *
            "and $(length(categories)) categories; expected one of each per interval",
        ),
    )
    names = unique(string.(lanes))
    row_of = Dict(name => row for (row, name) in enumerate(names))
    _check_intervals(names, [row_of[string(lane)] for lane in lanes], starts, stops)
    # A category of `nothing` or `missing` is no interval, as in the form from states.
    kept = [index for index in eachindex(categories) if !_no_state(categories[index])]
    # Typed, so that a table with no state left, all `nothing`, still draws its lanes.
    intervals = (;
        lane=Int[row_of[string(lanes[index])] for index in kept],
        start=Float64[starts[index] for index in kept],
        stop=Float64[stops[index] for index in kept],
        category=Any[categories[index] for index in kept],
    )
    return _plot_lanes!(axis, names, intervals; kwargs...)
end

function laneplot!(
    axis::Makie.Axis,
    edges::AbstractVector{<:Real},
    states::AbstractMatrix;
    lanes=nothing,
    limits=nothing,
    kwargs...,
)
    names = something(lanes, ["Lane $row" for row in axes(states, 1)])
    length(names) == size(states, 1) || throw(
        DimensionMismatch(
            "$(length(names)) lanes named for $(size(states, 1)) rows of states; " *
            "expected one name per row",
        ),
    )
    if limits !== nothing
        # Given limits, the rows are lines of numbers, each against its limit.
        eltype(states) <: Real || throw(
            ArgumentError(
                "lines against limits are numbers; the states given are " *
                "$(eltype(states))",
            ),
        )
        names = string.(names)
        return _plot_limit_lanes!(
            axis, names, names, Float64.(edges), Float64.(states), limits; kwargs...
        )
    end
    intervals = _state_intervals(edges, states)
    return _plot_lanes!(
        axis,
        string.(names),
        intervals;
        span=(Float64(first(edges)), Float64(last(edges))),
        kwargs...,
    )
end

function laneplot!(
    axis::Makie.Axis,
    run::ChipRun,
    what::Symbol,
    selection=nothing;
    quantity=TEMPERATURE,
    units=nothing,
    reduction=nothing,
    kwargs...,
)
    units = _joined_units(axis, units)
    what === :leader || throw(
        ArgumentError(
            "a run's lanes are :leader, or, given limits, its excursions over them; " *
            "not $(repr(what))",
        ),
    )
    _check_quantity(quantity)
    quantity === nothing &&
        throw(ArgumentError("a run's lanes need a quantity, such as TEMPERATURE"))
    # Asserted for JET, which cannot narrow an untyped keyword through the checks above:
    # a Quantity by now, since `_check_quantity` leaves a Quantity or nothing, and nothing
    # threw.
    shown = _in_units(quantity::Quantity, units)
    (; names, edges, values) = _run_lane_lines(run, selection, shown, reduction)
    (; leader) = _lead_series(values, _worse(quantity))
    states = reshape(
        Union{Nothing,Int}[group == 0 ? nothing : group for group in leader], 1, :,
    )
    palette = _group_colors()
    category_colors = Dict(
        group => _group_color(palette, group) for group in eachindex(names)
    )
    return _plot_lanes!(
        axis,
        ["leader"],
        _state_intervals(edges, states);
        category_colors,
        labels=names,
        span=(first(edges), last(edges)),
        kwargs...,
    )
end

function laneplot!(
    axis::Makie.Axis,
    run::ChipRun,
    selection=nothing;
    limits=nothing,
    quantity=TEMPERATURE,
    units=nothing,
    reduction=nothing,
    gate=nothing,
    band=nothing,
    conventions=(;),
    background=true,
    kwargs...,
)
    units = _joined_units(axis, units)
    limits === nothing && throw(
        ArgumentError(
            "a run's lanes need limits, Dict(\"/GPU\" => (peak=95,)), " *
            "or :leader for the group that leads",
        ),
    )
    _check_quantity(quantity)
    quantity === nothing &&
        throw(ArgumentError("a run's lanes need a quantity, such as TEMPERATURE"))
    # Asserted for JET, which cannot narrow an untyped keyword through the checks above:
    # a Quantity by now, since `_check_quantity` leaves a Quantity or nothing, and nothing
    # threw.
    shown = _in_units(quantity::Quantity, units)
    (; names, paths, edges, values) = _run_lane_lines(run, selection, shown, reduction)
    return _plot_limit_lanes!(
        axis,
        names,
        paths,
        edges,
        values,
        limits;
        quantity,
        units,
        gate,
        band,
        conventions,
        background,
        kwargs...,
    )
end

"""
    _plot_limit_lanes!(axis, names, paths, edges, lines, limits; quantity=nothing,
                       units=nothing, gate=nothing, band=nothing, conventions=(;),
                       background=true, attributes...) -> LanePlot

Draw into `axis` a lane for each line, a row of `lines` named by `names` or `paths`, in
`units`, or those of the plots in `axis` where it is `nothing`, that `limits` give a
`:peak` limit, or a `:trough` limit for a `quantity` worse lower: a bar for each of its
excursions past the limit, each line behind its lane unless `background` is `false`, and
the totals kept on the plot.
"""
function _plot_limit_lanes!(
    axis,
    names,
    paths,
    edges,
    lines,
    limits;
    quantity=nothing,
    units=nothing,
    gate=nothing,
    band=nothing,
    conventions=(;),
    background=true,
    attributes...,
)
    units = _joined_units(axis, units)
    _check_quantity(quantity)
    _check_conventions(conventions)
    shown = _in_units(quantity, units)
    worse = _worse(quantity)
    # The limit past which a line is worse: a ceiling on its peak, or for a quantity worse
    # lower, a floor under its trough; plain numbers, and a quantity with no way worse,
    # are against a ceiling.
    bound = worse === :lower ? :trough : :peak
    bounds = vec(_row_limits(limits, names, paths, [bound]))
    kept = findall(isfinite, bounds)
    kept_lines, limit = lines[kept, :], bounds[kept]
    levels = [_excursion_levels(shown, value, gate, band) for value in limit]
    (; intervals, totals) = _limit_lanes(
        edges, kept_lines, limit, first.(levels), last.(levels), worse; conventions...
    )
    rows = [
        (;
            lane=names[kept][row],
            count=totals.count[row],
            time_over=totals.time_over[row],
            rise=totals.rise[row],
        ) for row in eachindex(kept)
    ]
    return _plot_lanes!(
        axis,
        names[kept],
        intervals;
        category_colors=Dict(:over => Makie.to_color(_STYLE.limit_color)),
        legend=false,
        priority=(:over,),
        background=background ? (edges, kept_lines) : nothing,
        quantity,
        units,
        totals=rows,
        span=(first(edges), last(edges)),
        attributes...,
    )
end

"""
    _excursion_levels(quantity, limit::Real, gate, band) -> Tuple{Float64,Float64}

Return the gate and the band of a lane against `limit`, in the unit `quantity` is shown in:
`gate` and `band` where given, and otherwise `quantity`'s in the style, a fraction of
`limit` where the style says they are relative, and otherwise a distance in the engine's
unit, scaled to the one shown (3 K is 5.4 °F).

Throws `ArgumentError` where one is not given and the style gives the quantity, or plain
numbers, none, and for a gate or band that is not finite or is negative.
"""
function _excursion_levels(quantity, limit::Real, gate, band)
    look = quantity === nothing ? nothing : get(_look(quantity), :excursion, nothing)
    if look === nothing && (gate === nothing || band === nothing)
        name = quantity === nothing ? "plain numbers" : string(quantity.name)
        unit = quantity === nothing ? "their unit" : quantity.unit
        throw(
            ArgumentError(
                "the style gives $name no gate and band over a limit; give both, such " *
                "as gate=1.0, band=5.0, in $unit",
            ),
        )
    end
    # A distance takes the unit's factor and no offset.
    scale = if look === nothing
        1.0
    elseif look.relative
        abs(limit)
    else
        _from_engine(quantity.name, quantity.unit).factor
    end
    levels = (
        Float64(something(gate, look === nothing ? NaN : look.gate * scale)),
        Float64(something(band, look === nothing ? NaN : look.band * scale)),
    )
    for (name, level) in zip(("gate", "band"), levels)
        (isfinite(level) && level >= 0) || throw(
            ArgumentError(
                "the $name is $level; expected a distance inside the limit, finite and " *
                "not negative",
            ),
        )
    end
    return levels
end

"""
    _no_state(category) -> Bool

Return whether `category` stands for no state, a gap in its lane: `nothing` or `missing`.
"""
_no_state(category) = category === nothing || category === missing

"""
    _check_intervals(names, rows, starts, stops)

Throw `ArgumentError` for an interval whose stop is before its start, or whose start or
stop is not finite, naming it, its lane, its start and its stop.
"""
function _check_intervals(names, rows, starts, stops)
    for index in eachindex(starts, stops, rows)
        start, stop = starts[index], stops[index]
        (isfinite(start) && isfinite(stop) && start <= stop) || throw(
            ArgumentError(
                "interval $index, of lane $(repr(names[rows[index]])), runs from $start " *
                "to $stop; expected a start no later than its stop, both finite",
            ),
        )
    end
    return nothing
end

"""
    _plot_lanes!(axis, names, intervals; category_colors=nothing, labels=nothing,
                 legend=nothing, priority=(), background=nothing,
                 background_range=:fixed, quantity=nothing, units=nothing, totals=nothing,
                 merge=true, time_unit=nothing, span=nothing, attributes...) -> LanePlot

Draw `intervals`, as [`_state_intervals`](@ref) gives them, into `axis`, as lanes named
`names`, top first, below any lanes already there: the times, over `span` or the
intervals' own, in the axis's unit, reduced to the screen's columns where `merge` is set
(`priority` first), each category in its colour, named in the legend by `labels[category]`
or the category itself, as `legend` asks, with `background` behind,
`(edges, values)` in `units`, or those of the plots in `axis` where it is `nothing`, and
`totals` kept on the plot.
"""
function _plot_lanes!(
    axis,
    names,
    intervals;
    category_colors=nothing,
    labels=nothing,
    legend=nothing,
    priority=(),
    background=nothing,
    background_range=:fixed,
    quantity=nothing,
    units=nothing,
    totals=nothing,
    merge=true,
    time_unit=nothing,
    span=nothing,
    attributes...,
)
    units = _joined_units(axis, units)
    _check_quantity(quantity)
    _check_units(units)
    _check_legend(legend)
    earlier = [plot for plot in axis.scene.plots if plot isa LanePlot]
    # An instant, a start equal to its stop, holds no time: it draws nothing.
    lasting = findall(intervals.start .< intervals.stop)
    intervals = (;
        lane=intervals.lane[lasting],
        start=intervals.start[lasting],
        stop=intervals.stop[lasting],
        category=intervals.category[lasting],
    )
    times = [intervals.start; intervals.stop]
    background === nothing || append!(times, first(background))
    span = something(span, isempty(times) ? (0.0, 1.0) : extrema(times))
    # Joining an axis that draws time already, its unit, so that the lanes share its axis.
    unit = _joined_time_unit(axis, time_unit, collect(span))
    shown = merge ? _bin_intervals(intervals, span, _STYLE.columns; priority) : intervals
    # Colours from the whole table, so that they do not change with the zoom; the legend
    # names only what is drawn.
    legend_colors = filter(
        pair -> any(isequal(first(pair)), shown.category),
        _category_colors(intervals.category, category_colors),
    )
    behind = _lane_background(background, length(names), quantity, background_range)
    given = Dict{Symbol,Any}(attributes)
    given[:categories] = shown.category
    given[:lanes] = collect(names)
    given[:first_row] = sum(plot -> length(Makie.to_value(plot.lanes)), earlier; init=0)
    given[:legend_colors] = legend_colors
    given[:legend] = legend
    given[:legend_labels] = [
        labels === nothing ? string(category) : labels[category] for
        (category, _) in legend_colors
    ]
    given[:outlined] = behind !== nothing
    given[:time_unit] = unit.unit
    given[:quantity] = quantity
    given[:units] = units
    given[:totals] = totals
    if behind !== nothing
        given[:background_edges] = behind.edges ./ unit.factor
        given[:background_values] = behind.values
        given[:colormap] = behind.colormap
        given[:background_range] = background_range
    end
    plot = Makie.plot!(
        axis,
        LanePlot(
            (shown.start ./ unit.factor, shown.stop ./ unit.factor, shown.lane), given
        ),
    )
    # The ticks name every lane in the axis, each call's below the one before.
    every = [earlier; plot]
    ticks = (
        [_lane_height(each, row) for each in every for row in eachindex(each.lanes[])],
        [name for each in every for name in each.lanes[]],
    )
    _name_ticks!(axis, :yticks, ticks)
    _label_if_empty!(axis, :xlabel, _time_label(unit.unit))
    _keyed(axis) && _refresh_key!(axis)
    return plot
end

"""
    _category_colors(categories, colors) -> Vector{Pair}

Return each category of `categories` with its colour, in the order the categories first
appear: the colour `colors` gives it, where it is a key of `colors`, and otherwise the next
group colour in turn.
"""
function _category_colors(categories, colors)
    palette = _group_colors()
    pairs = Pair[]
    turn = 0
    for category in unique(categories)
        color = if colors !== nothing && haskey(colors, category)
            Makie.to_color(colors[category])
        else
            turn += 1
            _group_color(palette, turn)
        end
        push!(pairs, category => color)
    end
    return pairs
end

"""
    _lane_background(background, nlanes::Integer, quantity, range::Symbol)

Return the value drawn behind the lanes, `(; edges, values, colormap)`, from `background`,
`(edges, values)` with one row of `values` per lane, reduced to the screen's columns, the
worst value of each, in `quantity`'s colormap; or `nothing` where `background` is.

Throws `DimensionMismatch` for `values` with not one row per lane, and `ArgumentError` for a
`range` other than `:fixed` and `:values`.
"""
_lane_background(::Nothing, nlanes::Integer, quantity, range::Symbol) = nothing
function _lane_background(background, nlanes::Integer, quantity, range::Symbol)
    range in (:fixed, :values) || throw(
        ArgumentError("background_range is $(repr(range)); expected :fixed or :values")
    )
    edges, values = background
    length(edges) == size(values, 2) + 1 || throw(
        DimensionMismatch(
            "$(length(edges)) edges for $(size(values, 2)) Steps of background; " *
            "expected one more edge than Steps, the start of each Step and the end of " *
            "the last",
        ),
    )
    size(values, 1) == nlanes || throw(
        DimensionMismatch(
            "$(size(values, 1)) rows of background for $nlanes lanes; " *
            "expected one row per lane",
        ),
    )
    reduced = _column_worst(edges, values, _STYLE.columns, _worse(quantity))
    return (; edges=reduced.edges, values=reduced.values, colormap=_look(quantity).colormap)
end

"""
    _lane_in!(position, args...; axis=(;), kwargs...) -> Tuple

Draw lanes at `position`: an axis with the attributes `axis`, `laneplot!` there, and their
key. Return the axis and the plot.
"""
function _lane_in!(position, args...; axis=(;), kwargs...)
    ax = Makie.Axis(position; axis...)
    plot = laneplot!(ax, args...; kwargs...)
    _refresh_key!(ax)
    return ax, plot
end

"""
    _add_to_key!(parts, plot::LanePlot, axis)

Add to the key of `axis` the parts of `plot`: a colour bar of the value behind its lanes,
labelled by its quantity, where it draws one and the key has none yet; and its categories,
each by a bar of its colour, outlined where the bars are, where its `legend` asks for them,
as [`_shows_legend`](@ref) decides, a category an earlier set of lanes in the axis named
already being left out.
"""
function _add_to_key!(parts, plot::LanePlot, axis)
    if Makie.to_value(plot.background_values) !== nothing && parts.colorbar[] === nothing
        # The bar reads the plot, so that a range linked later reaches it.
        parts.colorbar[] = (; plot, label=_axis_label(_shown_quantity(plot)))
    end
    named = Makie.to_value(plot.legend_labels)
    _shows_legend(Makie.to_value(plot.legend), length(named)) || return nothing
    earlier = [
        label for each in axis.scene.plots if each isa LanePlot &&
            each !== plot &&
            _DRAWN[each] < _DRAWN[plot] &&
            _shows_legend(
                Makie.to_value(each.legend), length(Makie.to_value(each.legend_labels))
            ) for label in Makie.to_value(each.legend_labels)
    ]
    outlined = Makie.to_value(plot.outlined)
    for ((_, color), label) in zip(Makie.to_value(plot.legend_colors), named)
        label in earlier && continue
        push!(earlier, label)
        push!(parts.labels, label)
        push!(parts.elements, _lane_element(color, outlined))
    end
    return nothing
end

"""
    _lane_element(color, outlined::Bool) -> Makie.PolyElement

Return the legend's mark of a category drawn in `color`: a bar of the colour, or, where the
bars are `outlined` over a value behind, the outline of one.
"""
function _lane_element(color, outlined::Bool)
    outlined || return Makie.PolyElement(; color)
    return Makie.PolyElement(;
        color=Makie.RGBAf(0, 0, 0, 0),
        strokecolor=color,
        strokewidth=_STYLE.laneplot.outline_width,
    )
end

_drawn_time_unit(plot::LanePlot) = Makie.to_value(plot.time_unit)

"""
    Makie.extract_colormap(plot::LanePlot)

Let a colour bar show the colours of the value behind a [`laneplot`](@ref)'s lanes;
`nothing`, as Makie returns for a plot of no colormap, for lanes with no value behind them.
"""
function Makie.extract_colormap(plot::LanePlot)
    index = findfirst(child -> child isa Makie.Heatmap, plot.plots)
    return index === nothing ? nothing : Makie.extract_colormap(plot.plots[index])
end
