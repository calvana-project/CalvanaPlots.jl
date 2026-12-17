# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The trade-off between a gain and a cost over several runs, drawn by Makie from what
# `data/pareto/pareto_front.jl` finds.

"""
    paretoplot(gains, costs; names=nothing, gain_quantity=nothing, cost_quantity=nothing,
               gain_label="", cost_label="", limit=nothing, front=:line,
               <keyword arguments>)
    paretoplot(position::GridPosition, gains, costs; <keyword arguments>)
    paretoplot!(axis, gains, costs; <keyword arguments>)

Draw the trade-off between what several runs gain and what they cost: a point per run, its
gain across and its cost up, such as a speed and a peak temperature. The front, the runs no
other run beats, are marked in the first group colour, named, and joined; the other runs
are in the style's grey. `paretoplot` returns the figure, the axis and the plot; given a
`position`, such as `figure[1, 2]`, it draws there and returns the axis and the plot;
`paretoplot!` draws into an existing axis, with no label, and returns the plot.

- `gains` and `costs` hold one value per run, in the figure's `units` of their quantity, as
  [`Quantity`](@ref) says: `:plot`, the default, a temperature in °C, or `:engine`, in K,
  left out by `paretoplot!` in an axis that holds plots already, theirs; or plain numbers
  where it is `nothing`. `limit` is in the same unit as the costs. A run
  with a value that is not finite is not drawn.
- **Which way is better** on each axis follows its quantity: a temperature is better lower,
  as [`Quantity`](@ref)'s `worse` says. An axis of plain numbers, or of a quantity with no
  way worse, takes the gain as better higher and the cost as better lower. A run beats
  another where it is at least as good on both and better on one.
- **The front** is joined by straight lines with `front=:line`, the default, or by a
  staircase with `front=:steps`: from one run to the next, at the worse of their gains and
  the worse of their costs, the point both reach, so that it claims nothing between them.
- `limit` is a limit on the cost, a dotted line; a run past it, on the side that is worse,
  is drawn translucent and left off the front.
- `names` names the runs, one per run, a vector or a tuple, `run 1`, `run 2`, … where none
  are given. Those of the front are written below and to the right of them, each cut with
  `…` past the width the package's style allows a written name at its size; `paretoplot`
  widens its axis so that every name fits, again when the figure is resized, where
  `paretoplot!` leaves the axis to its owner. Hovering a run names it whole, with its gain
  and cost in their units.
- The axes are labelled by `gain_label` and `cost_label`, or by their quantity where none is
  given.

`plot.front_runs[]` holds the runs of the front, by number, in increasing order of gain.

# Errors

- `DimensionMismatch` for `costs` or `names` with not one per gain.
- `ArgumentError` for a quantity that is not a [`Quantity`](@ref), `units` neither `:plot`
  nor `:engine`, a `front` other than `:line` or `:steps`, a `limit` that is not a number,
  and `names` given as one string.

# Examples
```jldoctest
julia> using CalvanaPlots

julia> speeds = [1.00, 1.10, 1.22, 1.05, 1.15, 1.30];  # each run's speed, relative

julia> peaks = [78.0, 83.0, 91.0, 85.0, 80.0, 99.0];  # and its peak, in °C

julia> figure, axis, plot = paretoplot(speeds, peaks;
           names=["A1", "A2", "A3", "B1", "C2", "B3"],
           cost_quantity=CalvanaPlots.TEMPERATURE, gain_label="Speed (relative)",
           limit=95);

julia> plot.front_runs[]  # A2 and B1 are beaten by C2; B3 is over the limit
3-element Vector{Int64}:
 1
 5
 3
```
"""
Makie.@recipe ParetoPlot (gains, costs) begin
    "Each run's name, one per run, or `nothing`."
    names = nothing
    "The `Quantity` of the gains, or `nothing` for plain numbers."
    gain_quantity = nothing
    "The `Quantity` of the costs, or `nothing` for plain numbers."
    cost_quantity = nothing
    "The units the gains and costs are in and shown in: `:plot` or `:engine`."
    units = :plot
    "A limit on the cost, or `nothing`."
    limit = nothing
    "How the front is joined: `:line`, straight, or `:steps`, a staircase."
    front = :line
    "The colour of the front."
    color = nothing
    "The colour of the runs off the front."
    other_color = _STYLE.hint_color
    "The size of the names and the limit written."
    name_fontsize = _STYLE.label_fontsize
end

"""
    Makie.plot!(plot::ParetoPlot)

Draw a [`paretoplot`](@ref): the runs off the front, those past the limit, the front, its
names, and the limit.
"""
function Makie.plot!(plot::ParetoPlot)
    gains, costs = plot[1][], plot[2][]
    length(costs) == length(gains) || throw(
        DimensionMismatch(
            "$(length(costs)) costs for $(length(gains)) gains; " *
            "expected one of each per run",
        ),
    )
    _check_quantity(Makie.to_value(plot.gain_quantity), :gain_quantity)
    _check_quantity(Makie.to_value(plot.cost_quantity), :cost_quantity)
    units = Makie.to_value(plot.units)
    gain_quantity = _in_units(Makie.to_value(plot.gain_quantity), units)
    cost_quantity = _in_units(Makie.to_value(plot.cost_quantity), units)
    joining = Makie.to_value(plot.front)
    joining in (:line, :steps) ||
        throw(ArgumentError("front is $(repr(joining)); expected :line or :steps"))
    names = _given_names(Makie.to_value(plot.names), length(gains), "run")
    gain_better = _better(gain_quantity, :higher)
    cost_better = _better(cost_quantity, :lower)
    limit = Makie.to_value(plot.limit)
    limit === nothing ||
        limit isa Real ||
        throw(
            ArgumentError(
                "limit is $(repr(limit)); expected one number on the cost, such as 95"
            ),
        )
    over = [_over_limit(cost, limit, cost_better) for cost in costs]
    front = _pareto_front(gains, costs, .!over, gain_better, cost_better)
    Makie.add_constant!(plot.attributes, :front_runs, front)

    point(run) = Makie.Point2f(gains[run], costs[run])
    drawn(run) = isfinite(gains[run]) && isfinite(costs[run])
    label(run) = join(
        (
            names[run],
            "gain $(_value_text(gains[run], gain_quantity, :long))",
            "cost $(_value_text(costs[run], cost_quantity, :long))",
        ),
        '\n',
    )
    others = [
        run for run in eachindex(gains) if drawn(run) && !over[run] && !(run in front)
    ]
    past = [run for run in eachindex(gains) if drawn(run) && over[run]]
    other = Makie.to_color(Makie.to_value(plot.other_color))
    for (runs, alpha) in ((others, 1.0), (past, _STYLE.compared_alpha))
        isempty(runs) && continue
        Makie.scatter!(
            plot,
            point.(runs);
            color=Makie.RGBAf(other.r, other.g, other.b, other.alpha * alpha),
            markersize=_STYLE.markersize,
            inspector_label=(_, k, _) -> label(runs[k]),
        )
    end

    given = Makie.to_value(plot.color)
    color = given === nothing ? _group_color(_group_colors(), 1) : given
    if !isempty(front)
        line = if joining === :line
            point.(front)
        else
            [
                Makie.Point2f(p...) for
                p in _front_steps(gains, costs, front, gain_better, cost_better)
            ]
        end
        Makie.lines!(plot, line; color, linewidth=_STYLE.line_width, inspectable=false)
        Makie.scatter!(
            plot,
            point.(front);
            color,
            markersize=_STYLE.rankplot.markersize,
            inspector_label=(_, k, _) -> label(front[k]),
        )
        fontsize = Makie.to_value(plot.name_fontsize)
        Makie.text!(
            plot,
            point.(front);
            text=[_fitted_name(names[run], fontsize) for run in front],
            align=(:left, :top),
            offset=_NAME_OFFSET,
            color,
            fontsize=plot.name_fontsize,
            inspectable=false,
        )
    end

    if limit !== nothing && isfinite(limit)
        Makie.hlines!(
            plot,
            [Float64(limit)];
            color=_STYLE.limit_color,
            linestyle=_STYLE.limit_linestyle,
            inspectable=false,
        )
        right = maximum(x -> isfinite(x) ? Float64(x) : -Inf, gains; init=(-Inf))
        isfinite(right) && Makie.text!(
            plot,
            [Makie.Point2f(right, limit)];
            text=["limit $(_value_text(limit, cost_quantity))"],
            align=(:right, :bottom),
            offset=(0, 2),
            fontsize=plot.name_fontsize,
            inspectable=false,
        )
    end
    return plot
end

"""
    _NAME_OFFSET

Where a name is written from its mark, in pixels: right of it and below it.
"""
const _NAME_OFFSET = (5, -3)

"""
    _make_room_for_names!(axis, plot::ParetoPlot)

Give `axis` the span that holds every run and every name of the front written beside its
mark, below and to the right; again whenever the axis is laid out anew, as when the figure
is resized. The width of a name is reckoned as [`_fitted_name`](@ref) reckons it.
"""
function _make_room_for_names!(axis, plot)
    gains, costs = plot[1][], plot[2][]
    front = plot.front_runs[]
    fontsize = Makie.to_value(plot.name_fontsize)
    names = _given_names(Makie.to_value(plot.names), length(gains), "run")
    widths = [
        _STYLE.glyph_width * fontsize * length(_fitted_name(names[run], fontsize)) +
        first(_NAME_OFFSET) for run in front
    ]
    height = fontsize - last(_NAME_OFFSET)
    func = Makie.transform_func(plot)
    xf, yf = func isa Tuple ? (func[1], func[2]) : (identity, identity)
    limit = Makie.to_value(plot.limit)
    xs = Float64[xf(gain) for gain in gains if isfinite(gain)]
    ys = Float64[yf(cost) for cost in costs if isfinite(cost)]
    limit === nothing || !isfinite(limit) || push!(ys, yf(limit))
    function fit(area)
        width, tall = area.widths
        xlow, xhigh = _span_with_labels(xs, xf.(gains[front]), widths, width, :high)
        ylow, yhigh = _span_with_labels(
            ys, yf.(costs[front]), fill(height, length(front)), tall, :low
        )
        xi, yi = Makie.inverse_transform(xf), Makie.inverse_transform(yf)
        Makie.limits!(axis, (xi(xlow), xi(xhigh)), (yi(ylow), yi(yhigh)))
        return nothing
    end
    fit(axis.scene.viewport[])
    Makie.on(fit, axis.scene.viewport)
    return nothing
end

"""
    Makie.args_preferred_axis(::Type{<:ParetoPlot}, gains, costs)

Let `paretoplot(gains, costs)` draw into a 2D `Axis`.
"""
Makie.args_preferred_axis(::Type{<:ParetoPlot}, gains, costs) = Makie.Axis

function paretoplot!(
    axis::Makie.Axis,
    gains::AbstractVector{<:Real},
    costs::AbstractVector{<:Real};
    kwargs...,
)
    attributes = Dict{Symbol,Any}(kwargs)
    attributes[:units] = _joined_units(axis, get(attributes, :units, nothing))
    return Makie.plot!(axis, ParetoPlot((gains, costs), attributes))
end

function paretoplot(
    gains::AbstractVector{<:Real}, costs::AbstractVector{<:Real}; figure=(;), kwargs...
)
    return _figure_form(_paretoplot_in!, figure, gains, costs; kwargs...)
end

function paretoplot(
    position::Makie.GridPosition,
    gains::AbstractVector{<:Real},
    costs::AbstractVector{<:Real};
    kwargs...,
)
    return _position_form(_paretoplot_in!, position, gains, costs; kwargs...)
end

"""
    _paretoplot_in!(position, gains, costs; axis=(;), attributes...) -> Tuple

Draw a trade-off at `position`: an axis with the attributes `axis`, labelled by `gain_label`
and `cost_label`, or by the quantities where none is given, and wide enough for the names
of the front. Return the axis and the plot.
"""
function _paretoplot_in!(position, gains, costs; axis=(;), attributes...)
    labels = (:gain_label, :cost_label)
    _check_quantity(get(attributes, :gain_quantity, nothing), :gain_quantity)
    _check_quantity(get(attributes, :cost_quantity, nothing), :cost_quantity)
    units = something(get(attributes, :units, nothing), :plot)
    gain_quantity = _in_units(get(attributes, :gain_quantity, nothing), units)
    cost_quantity = _in_units(get(attributes, :cost_quantity, nothing), units)
    # A label given is passed on whatever it is, rich text included; only an empty string
    # is replaced by the quantity's.
    function named(label, quantity)
        (label isa AbstractString && isempty(label) && quantity !== nothing) || return label
        return _axis_label(quantity)
    end
    xlabel = named(get(attributes, :gain_label, ""), gain_quantity)
    ylabel = named(get(attributes, :cost_label, ""), cost_quantity)
    ax = Makie.Axis(position; xlabel, ylabel, axis...)
    rest = (; (key => value for (key, value) in pairs(attributes) if !(key in labels))...)
    plot = paretoplot!(ax, gains, costs; rest...)
    _make_room_for_names!(ax, plot)
    return ax, plot
end
