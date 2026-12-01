# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# Lanes of intervals over time, one row each, a bar per interval coloured by what it is, and
# a value shaded behind, drawn by Makie from what `data/lanes/` computes.

"""
    laneplot(lanes, starts, stops, categories; colors=nothing, background=nothing,
             quantity=nothing, merge=true, time_unit=nothing, <keyword arguments>)
    laneplot(edges, states::AbstractMatrix; lanes=nothing, <keyword arguments>)
    laneplot(run::ChipRun, :leader[, selection]; quantity=TEMPERATURE, reduction=nothing,
             <keyword arguments>)
    laneplot(run::ChipRun[, selection]; limits, quantity=TEMPERATURE, reduction=nothing,
             band=$(_STYLE.laneplot.band), background=true, <keyword arguments>)
    laneplot(position::GridPosition, args...; <keyword arguments>)
    laneplot!(axis, args...; <keyword arguments>)

Draw lanes over time, one row per lane, its name on the left, and a bar for each interval
from its start to its stop, coloured by what it is. `laneplot` returns the figure, the axis
and the plot, with a legend of the categories to the right; given a `position`, such as
`figure[1, 2]`, it draws there and returns the axis and the plot; `laneplot!` draws into an
existing axis, with no legend, and returns the plot.

# The forms

- **Intervals**: `lanes`, `starts`, `stops` and `categories` hold one interval per index,
  its lane's name, its start and stop in seconds, and what it is, as the columns of a
  table: `laneplot(h.core, h.start, h.stop, h.task)`. The lanes are drawn in the order
  their names first appear, top first. A lane's intervals are taken not to overlap.
- **A state at every *Step***: `states` holds one row per lane and one column per *Step*,
  each *Step* `k` from `edges[k]` to `edges[k + 1]`, in seconds; it is cut into intervals
  where a lane's state changes, a state of `nothing` or `missing` leaving a gap. `lanes`
  names the rows, `Lane 1`, `Lane 2`, … where none are given.
- **The leader of a run**: one lane, `leader`, a bar per stretch of *Steps* in which one
  group holds the worst value, the one [`leadplot`](@ref) finds, its groups as
  [`groupplot`](@ref) takes `selection` and reduces each group, the run's start left out.
- **A run against its limits**: a lane for each group with a limit, a bar wherever its line,
  reduced as `groupplot` reduces it, is over its `:peak` limit, above it, or below it for a
  quantity worse lower. `limits` are given as [`rankplot`](@ref) takes them, by name or
  path, `Dict("/GPU" => (peak=95,))`, in the unit shown. Each lane ends with what a
  sign-off quotes: how many times it went over, how long in all, and its fastest rise, the
  time from standing `band` inside the limit to crossing it: `2× · 4.1 ms · 10 K in 0.8
  ms`.

# What is drawn

- The time axis is in `time_unit`, as [`timeplot`](@ref) takes it, the one that reads best
  for the times where none is given, so that lanes stacked under a `timeplot` of the same
  run line up.
- A category takes the group colours in turn, in the order it first appears, the same on
  every lane, and is named in the legend; `colors`, a `Dict` from a category to a colour,
  changes any. A run's leader takes each group's own colour, as `groupplot` gives it. Bars
  over a limit take the style's colour for a limit and have no legend.
- `background`, `(edges, values)` with one row of `values` per lane in the lanes' order, is
  drawn as each lane's ground, in `quantity`'s colours, and the bars are outlined over it. A
  run against its limits draws each group's line there unless `background=false`, so that
  a near miss, which draws no bar, still shows.
- Where `merge` is set, a lane is drawn as the screen can show it, about
  $(_STYLE.columns) columns across: in a column where it changes state more than once, it
  takes the category that holds the column longest, a gap included, and, over a limit, the
  bar wherever the column holds any time over; every other bar keeps its edges. The totals
  are worked out before any merge.

# Errors

- `DimensionMismatch` for intervals' columns of different lengths, `edges` with not one
  more value than `states` has columns, `lanes` with not one name per row, and a
  `background` with not one row per lane.
- `ArgumentError` for a run's form other than `:leader`, a run with no `limits` and no
  `:leader`, a `quantity` that is not a [`Quantity`](@ref), a `time_unit` naming no unit,
  and `limits` as `rankplot` refuses them.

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
    "Each category in the legend's order, with its colour."
    category_colors = Pair[]
    "Whether a bar is outlined, over a value behind, rather than filled."
    outlined = false
    "The edges in time of the value behind the lanes, or `nothing` for none."
    background_edges = nothing
    "The value behind the lanes, one row per lane and one column between two edges."
    background_values = nothing
    "The colormap of the value behind."
    colormap = _STYLE.other_quantity.colormap
    "The values the colormap spans."
    colorrange = (0.0, 1.0)
    "The text at the end of each lane, one per lane, or `nothing`."
    totals = nothing
    "The time the text at each lane's end is set against, the right end of the lanes."
    totals_at = 0.0
    "Whether the legend names the categories."
    legend_entries = true
    "The name of each category in the legend, in the order of `category_colors`."
    legend_labels = String[]
    "The height of a bar, as a share of its lane's."
    barheight = _STYLE.laneplot.bar_height
end

"""
    Makie.plot!(plot::LanePlot)

Draw a [`laneplot`](@ref): the value behind each lane, then each category's bars in one
call, then the text at each lane's end.
"""
function Makie.plot!(plot::LanePlot)
    starts, stops, rows = Makie.to_value.((plot.starts, plot.stops, plot.rows))
    categories = Makie.to_value(plot.categories)
    nlanes = length(Makie.to_value(plot.lanes))
    height = Makie.to_value(plot.barheight)
    outlined = Makie.to_value(plot.outlined)
    edges = Makie.to_value(plot.background_edges)
    if edges !== nothing
        # Lane `row` stands at height `nlanes - row + 1`, the first on top.
        cells = permutedims(Makie.to_value(plot.background_values)[end:-1:1, :])
        Makie.heatmap!(
            plot,
            edges,
            0.5:1:(nlanes + 0.5),
            cells;
            colormap=plot.colormap,
            colorrange=plot.colorrange,
            nan_color=:transparent,
            inspectable=false,
        )
    end
    for (category, color) in Makie.to_value(plot.category_colors)
        bars = [
            Makie.Rect2f(
                starts[index],
                nlanes - rows[index] + 1 - height / 2,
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
    totals = Makie.to_value(plot.totals)
    if totals !== nothing
        right = Makie.to_value(plot.totals_at)
        Makie.text!(
            plot,
            [Makie.Point2f(right, nlanes - row + 1) for row in 1:nlanes];
            text=totals,
            align=(:right, :center),
            offset=(-4, 0),
            fontsize=_STYLE.label_fontsize,
            strokecolor=_STYLE.tilemap.name_halo_color,
            strokewidth=_STYLE.tilemap.name_halo_width,
            inspectable=false,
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
    axis=(;),
    kwargs...,
)
    return _lane_figure(figure, axis, lanes, starts, stops, categories; kwargs...)
end

function laneplot(
    edges::AbstractVector{<:Real}, states::AbstractMatrix; figure=(;), axis=(;), kwargs...
)
    return _lane_figure(figure, axis, edges, states; kwargs...)
end

function laneplot(run::ChipRun, args...; figure=(;), axis=(;), kwargs...)
    return _lane_figure(figure, axis, run, args...; kwargs...)
end

function laneplot(position::Makie.GridPosition, args...; axis=(;), kwargs...)
    return Makie.AxisPlot(_lane_at(position, axis, args...; kwargs...)...)
end

"""
    laneplot!(axis, lanes, starts, stops, categories; <keyword arguments>)
    laneplot!(axis, edges, states::AbstractMatrix; <keyword arguments>)
    laneplot!(axis, run::ChipRun, :leader[, selection]; <keyword arguments>)
    laneplot!(axis, run::ChipRun[, selection]; limits, <keyword arguments>)

Draw a [`laneplot`](@ref) into `axis` and return the plot.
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
    intervals = (;
        lane=[row_of[string(lane)] for lane in lanes],
        start=Float64.(starts),
        stop=Float64.(stops),
        category=collect(categories),
    )
    return _plot_lanes!(axis, names, intervals; kwargs...)
end

function laneplot!(
    axis::Makie.Axis,
    edges::AbstractVector{<:Real},
    states::AbstractMatrix;
    lanes=nothing,
    kwargs...,
)
    names = something(lanes, ["Lane $row" for row in axes(states, 1)])
    length(names) == size(states, 1) || throw(
        DimensionMismatch(
            "$(length(names)) lanes named for $(size(states, 1)) rows of states; " *
            "expected one name per row",
        ),
    )
    intervals = _state_intervals(edges, states)
    return _plot_lanes!(axis, string.(names), intervals; kwargs...)
end

function laneplot!(
    axis::Makie.Axis,
    run::ChipRun,
    what::Symbol,
    selection=nothing;
    quantity=TEMPERATURE,
    reduction=nothing,
    kwargs...,
)
    what === :leader || throw(
        ArgumentError(
            "a run's lanes are :leader, or, given limits, the time above them; " *
            "not $(repr(what))",
        ),
    )
    _check_quantity(quantity)
    quantity === nothing &&
        throw(ArgumentError("a run's lanes need a quantity, such as TEMPERATURE"))
    (; names, edges, values) = _run_lane_lines(run, selection, quantity, reduction)
    (; leader) = _lead_series(values, quantity.worse)
    states = reshape(
        Union{Nothing,Int}[group == 0 ? nothing : group for group in leader], 1, :,
    )
    intervals = _state_intervals(edges, states)
    palette = _group_colors()
    colors = Dict(
        group => palette[mod1(group, length(palette))] for group in eachindex(names)
    )
    return _plot_lanes!(
        axis, ["leader"], intervals; colors, labels=names, quantity=nothing, kwargs...
    )
end

function laneplot!(
    axis::Makie.Axis,
    run::ChipRun,
    selection=nothing;
    limits=nothing,
    quantity=TEMPERATURE,
    reduction=nothing,
    band=_STYLE.laneplot.band,
    background=true,
    time_unit=nothing,
    kwargs...,
)
    limits === nothing && throw(
        ArgumentError(
            "a run's lanes need limits, Dict(\"/GPU\" => (peak=95,)), " *
            "or :leader for the group that leads",
        ),
    )
    _check_quantity(quantity)
    quantity === nothing &&
        throw(ArgumentError("a run's lanes need a quantity, such as TEMPERATURE"))
    (; names, paths, edges, values) = _run_lane_lines(run, selection, quantity, reduction)
    peaks = vec(_row_limits(limits, names, paths, [:peak]))
    kept = findall(isfinite, peaks)
    lines, limit = values[kept, :], peaks[kept]
    intervals = _state_intervals(edges, _over_states(lines, limit, quantity.worse))
    unit = _shown_time_unit(time_unit, edges)
    totals = [
        _totals_text(
            _limit_totals(edges, view(lines, row, :), limit[row], band, quantity.worse),
            band,
            quantity,
            unit,
        ) for row in eachindex(kept)
    ]
    return _plot_lanes!(
        axis,
        names[kept],
        intervals;
        colors=Dict(:over => Makie.to_color(_STYLE.limit_color)),
        legend_entries=false,
        prefer=:over,
        background=background ? (edges, lines) : nothing,
        quantity,
        totals,
        time_unit,
        kwargs...,
    )
end

"""
    _totals_text(totals, band, quantity::Quantity, unit) -> String

Return what a lane over a limit says at its end: how many times, how long in all and the
fastest rise, as `2× · 4.1 ms · 10 K in 0.8 ms`, the times in `unit`, the rise left out
where none was measured, and `never over` where it never was.
"""
function _totals_text(totals, band, quantity::Quantity, unit)
    totals.count == 0 && return "never over"
    shown(time) = "$(round(time / unit.factor; sigdigits=2)) $(unit.unit)"
    text = "$(totals.count)× · $(shown(totals.time_over))"
    isnan(totals.rise) && return text
    band_unit = quantity.name === :temperature ? "K" : quantity.unit
    return text * " · $(round(band; sigdigits=2)) $band_unit in $(shown(totals.rise))"
end

"""
    _plot_lanes!(axis, names, intervals; colors=nothing, labels=nothing,
                 legend_entries=true, prefer=nothing, background=nothing,
                 quantity=nothing, totals=nothing, merge=true, time_unit=nothing,
                 attributes...) -> LanePlot

Draw `intervals`, as [`_state_intervals`](@ref) gives them, into `axis`, as lanes named
`names`, top first: the times in the axis's unit, merged to the screen's columns where
`merge` is set (`prefer` winning a crowded column wherever it is present), each category in
its colour, named in the legend by `labels[category]` or the category itself unless
`legend_entries` is `false`, with `background` behind, `(edges, values)`, and `totals` at
each lane's end.
"""
function _plot_lanes!(
    axis,
    names,
    intervals;
    colors=nothing,
    labels=nothing,
    legend_entries=true,
    prefer=nothing,
    background=nothing,
    quantity=nothing,
    totals=nothing,
    merge=true,
    time_unit=nothing,
    attributes...,
)
    _check_quantity(quantity)
    times = [intervals.start; intervals.stop]
    background === nothing || append!(times, first(background))
    unit = _shown_time_unit(time_unit, times)
    category_colors = _category_colors(intervals.category, colors)
    span = isempty(times) ? (0.0, 1.0) : extrema(times)
    shown = merge ? _merge_intervals(intervals, span, _STYLE.columns; prefer) : intervals
    behind = _lane_background(background, length(names), quantity)
    given = Dict{Symbol,Any}(attributes)
    given[:categories] = shown.category
    given[:lanes] = collect(names)
    given[:category_colors] = category_colors
    given[:outlined] = behind !== nothing
    if behind !== nothing
        given[:background_edges] = behind.edges ./ unit.factor
        given[:background_values] = behind.values
        given[:colormap] = behind.colormap
        given[:colorrange] = behind.colorrange
    end
    given[:totals] = totals
    given[:totals_at] = last(span) / unit.factor
    given[:legend_entries] = legend_entries
    given[:legend_labels] = [
        labels === nothing ? string(category) : labels[category] for
        (category, _) in category_colors
    ]
    plot = Makie.plot!(
        axis,
        LanePlot(
            (shown.start ./ unit.factor, shown.stop ./ unit.factor, shown.lane), given
        ),
    )
    nlanes = length(names)
    axis.yticks = (collect(nlanes:-1:1), collect(names))
    isempty(axis.xlabel[]) && (axis.xlabel = "Time ($(unit.unit))")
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
            palette[mod1(turn, length(palette))]
        end
        push!(pairs, category => color)
    end
    return pairs
end

"""
    _lane_background(background, nlanes::Integer, quantity)

Return the value drawn behind the lanes, `(; edges, values, colormap, colorrange)`, from
`background`, `(edges, values)` with one row of `values` per lane, reduced to the screen's
columns, the worst value of each, in `quantity`'s colours and range; or `nothing` where
`background` is.

Throws `DimensionMismatch` for `values` with not one row per lane.
"""
_lane_background(::Nothing, nlanes::Integer, quantity) = nothing
function _lane_background(background, nlanes::Integer, quantity)
    edges, values = background
    size(values, 1) == nlanes || throw(
        DimensionMismatch(
            "$(size(values, 1)) rows of background for $nlanes lanes; " *
            "expected one row per lane",
        ),
    )
    worse = quantity === nothing ? :higher : quantity.worse
    reduced = _column_worst(edges, values, _STYLE.columns, worse)
    look = _look(quantity)
    return (;
        edges=reduced.edges,
        values=reduced.values,
        colormap=look.colormap,
        colorrange=_lane_color_range(reduced.values, quantity),
    )
end

"""
    _lane_color_range(values, quantity) -> Tuple{Float64,Float64}

Return the colour range a value behind the lanes is drawn in: the style's fixed range for
`quantity`, in the unit shown, where it has one, and otherwise the span of the finite
`values`.
"""
function _lane_color_range(values, quantity)
    fixed = _look(quantity).range
    if fixed !== nothing && quantity !== nothing
        return Tuple(_to_shown_unit!(collect(Float64, fixed), quantity))
    end
    finite = filter(isfinite, values)
    isempty(finite) && return (0.0, 1.0)
    low, high = extrema(finite)
    return low < high ? (low, high) : (low - 0.5, high + 0.5)
end

"""
    _lane_figure(figure, axis, args...; kwargs...) -> Makie.FigureAxisPlot

Make a figure with the attributes `figure`, and draw lanes in its first cell, as
[`_lane_at`](@ref) draws them.
"""
function _lane_figure(figure, axis, args...; kwargs...)
    fig = Makie.Figure(; figure...)
    ax, plot = _lane_at(fig[1, 1], axis, args...; kwargs...)
    return Makie.FigureAxisPlot(fig, ax, plot)
end

"""
    _lane_at(position, axis, args...; kwargs...) -> Tuple

Draw lanes at `position`, in a layout of its own: an axis with the attributes `axis`,
`laneplot!` there, and the legend of its categories to its right. Return the axis and the
plot.
"""
function _lane_at(position, axis, args...; kwargs...)
    ax = Makie.Axis(Makie.GridLayout(position)[1, 1]; axis...)
    plot = laneplot!(ax, args...; kwargs...)
    _lane_legend!(ax, plot)
    return ax, plot
end

"""
    _lane_legend!(axis, plot::LanePlot)

Put to the right of `axis` a legend of the categories `plot` draws, each by a bar of its
colour, in place of the one there; none where its categories have no legend.
"""
function _lane_legend!(axis, plot)
    Makie.to_value(plot.legend_entries) || return _set_legend!(axis, [], String[])
    pairs = Makie.to_value(plot.category_colors)
    outlined = Makie.to_value(plot.outlined)
    elements = [
        if outlined
            Makie.PolyElement(;
                color=Makie.RGBAf(0, 0, 0, 0),
                strokecolor=color,
                strokewidth=_STYLE.laneplot.outline_width,
            )
        else
            Makie.PolyElement(; color)
        end for (_, color) in pairs
    ]
    return _set_legend!(axis, elements, Makie.to_value(plot.legend_labels))
end
