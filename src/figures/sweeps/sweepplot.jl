# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# A sweep: one answer per run against the setting the runs differ in, drawn by Makie, the
# crossings of a limit from `data/sweeps/crossings.jl`.

"""
    sweepplot(settings, answers; names=nothing, answer=:peak, quantity=nothing,
              label="", limits=nothing, <keyword arguments>)
    sweepplot(position::GridPosition, settings, answers; <keyword arguments>)
    sweepplot!(axis, settings, answers; <keyword arguments>)

Draw a sweep: several runs that differ in one setting, such as a sink's heat transfer, each
giving one answer per group, such as a block's peak temperature; the setting across,
labelled `label`, the answer up, labelled by `quantity`. Each group is a marker per run and
a line through them, in the runs' order of setting, in the group colours. `sweepplot`
returns the figure, the axis and the plot, with a legend of the groups to the right;
given a `position`, such as `figure[1, 2]`, it draws there and returns the axis and the
plot. `sweepplot!` draws into an existing axis and returns the plot, with no label and no
legend, which are the axis's own.

- `settings` holds each run's setting, and `answers` each run's answer, a vector for one
  group or a matrix, a row per run and a column per group, in the unit `quantity` is shown
  in (°C for a temperature), or plain numbers where it is `nothing`. A run whose setting or
  answer is not finite is not drawn, and its group's line joins the runs on either side.
- `names` names the groups, one per column, a vector or a tuple; the legend shows them
  where they are given and no more than the package's style allows a legend, ten, unless
  `legend` set to `true` or `false` decides.
- `limits` maps a group's name to its limits by answer, `answer` naming which applies to
  these numbers: `Dict("/GPU" => (peak=95,), "/HBM*" => (peak=85,))`, a `*` standing for
  any characters, as [`rankplot`](@ref) takes them. Each limit is a dotted line, written
  once for the groups that share it.
- **Where a line crosses its limit**, passing from one side to the other, the crossing is a
  hollow dot on the limit, with a dotted line from it down to the bottom of the axis, its
  setting written there. The setting is estimated on the line as drawn between the two runs
  on either side, straight in the logarithm of the setting on a logarithmic axis; a line
  that crosses back is marked at each crossing. A run exactly on the limit is a crossing
  where the line goes on to the other side; one that touches the limit and turns back, or
  starts or ends on it, is not.

A logarithmic axis for the setting is Makie's: `axis=(xscale=log10,)`.

`plot.crossings[]` holds each group's crossings, a vector of settings per group, and
`plot.sweep_bottom[]` the height the dotted lines go down to, which `sweepplot` gives its
axis as the bottom.

# Errors

- `DimensionMismatch` for `answers` with not one row per setting, and `names` with not one
  per group.
- `ArgumentError` for a `quantity` that is not a [`Quantity`](@ref), `names` given as one
  string, and `limits` as [`rankplot`](@ref) refuses them.

# Examples
```jldoctest
julia> using CalvanaPlots

julia> settings = [0.5, 1.0, 2.0, 4.0];  # a sink's heat transfer, W/K

julia> peaks = [118.0 101.0; 104.0 92.0; 91.0 83.5; 81.5 76.5];  # in °C

julia> figure, axis, plot = sweepplot(settings, peaks; names=["/GPU", "/CPU"],
           quantity=CalvanaPlots.TEMPERATURE, label="Sink heat transfer (W/K)",
           limits=Dict("*" => (peak=95,)));

julia> plot.crossings[]  # each group's settings at its limit: the CPU's lies before 1 W/K
2-element Vector{Vector{Float64}}:
 [1.6923076923076923]
 [0.8333333333333333]
```
"""
Makie.@recipe SweepPlot (settings, answers) begin
    "Each group's name, one per column of the answers, or `nothing`."
    names = nothing
    "The name of the answer the limits are looked up by, such as `:peak`."
    answer = :peak
    "The `Quantity` the answers are shown as, or `nothing` for plain numbers."
    quantity = nothing
    "Each group's limits by answer, by the group's name or a pattern, or `nothing`."
    limits = nothing
    "Whether the legend of the groups is shown; left out, where they are named and few."
    legend = nothing
    "The fill of a crossing's hollow dot."
    crossing_fill = _STYLE.sweepplot.crossing_fill
    "The size of a crossing's dot, in pixels."
    crossing_markersize = _STYLE.sweepplot.crossing_markersize
    "The size of the settings and limits written."
    name_fontsize = _STYLE.label_fontsize
end

"""
    Makie.plot!(plot::SweepPlot)

Draw a [`sweepplot`](@ref): each group's line, its limit, and each crossing of it.
"""
function Makie.plot!(plot::SweepPlot)
    settings, answers = plot[1][], _answer_matrix(plot[2][])
    size(answers, 1) == length(settings) || throw(
        DimensionMismatch(
            "$(size(answers, 1)) runs of answers for $(length(settings)) settings; " *
            "expected one row of answers per setting",
        ),
    )
    quantity = Makie.to_value(plot.quantity)
    _check_quantity(quantity)
    names = _sweep_names(Makie.to_value(plot.names), size(answers, 2))
    limits = vec(
        _row_limits(
            Makie.to_value(plot.limits), names, names, [Makie.to_value(plot.answer)]
        ),
    )
    (; forward, inverse) = _setting_scale(plot)
    crossings = [
        _crossings(settings, view(answers, :, k), limits[k]; forward, inverse) for
        k in eachindex(limits)
    ]
    Makie.add_constant!(plot.attributes, :crossings, crossings)
    bottom = _sweep_bottom(answers, limits)
    Makie.add_constant!(plot.attributes, :sweep_bottom, bottom)

    palette = _group_colors()
    order = sortperm(settings)
    for k in axes(answers, 2)
        color = palette[mod1(k, length(palette))]
        kept = [
            run for run in order if isfinite(settings[run]) && isfinite(answers[run, k])
        ]
        Makie.scatterlines!(
            plot,
            Float64.(settings[kept]),
            Float64.(answers[kept, k]);
            color,
            linewidth=_STYLE.line_width,
            markersize=_STYLE.markersize,
        )
    end

    shown = unique(filter(isfinite, limits))
    # Makie's `hlines` cannot give the axis its limits with no line, so none is made then.
    isempty(shown) || Makie.hlines!(
        plot,
        shown;
        color=_STYLE.limit_color,
        linestyle=_STYLE.limit_linestyle,
        inspectable=false,
    )
    unit = quantity === nothing ? "" : " $(quantity.unit)"
    # The limits are written at the largest setting drawn, whatever its sign; with no
    # setting drawn there is nowhere to write them.
    right = maximum(x -> isfinite(x) ? Float64(x) : -Inf, settings; init=(-Inf))
    written = isfinite(right) ? shown : Float64[]
    Makie.text!(
        plot,
        [Makie.Point2f(right, limit) for limit in written];
        text=["limit $(_short_number(limit))$unit" for limit in written],
        align=(:right, :bottom),
        offset=(0, 2),
        fontsize=plot.name_fontsize,
        inspectable=false,
    )

    for (k, xs) in enumerate(crossings)
        isempty(xs) && continue
        color = palette[mod1(k, length(palette))]
        Makie.linesegments!(
            plot,
            [
                point for x in xs for
                point in (Makie.Point2f(x, limits[k]), Makie.Point2f(x, bottom))
            ];
            color,
            linestyle=_STYLE.limit_linestyle,
            inspectable=false,
        )
        Makie.scatter!(
            plot,
            [Makie.Point2f(x, limits[k]) for x in xs];
            color=plot.crossing_fill,
            strokecolor=color,
            strokewidth=_STYLE.sweepplot.crossing_strokewidth,
            markersize=plot.crossing_markersize,
            inspectable=false,
        )
        Makie.text!(
            plot,
            [Makie.Point2f(x, bottom) for x in xs];
            text=[_short_number(x) for x in xs],
            align=(:left, :bottom),
            offset=(3, 2),
            color,
            fontsize=plot.name_fontsize,
            inspectable=false,
        )
    end
    return plot
end

"""
    _answer_matrix(answers::AbstractVecOrMat{<:Real}) -> AbstractMatrix

Return `answers` as a matrix, a row per run and a column per group: a vector as one column.
"""
_answer_matrix(answers::AbstractMatrix{<:Real}) = answers
_answer_matrix(answers::AbstractVector{<:Real}) = reshape(answers, :, 1)

"""
    _setting_scale(plot) -> @NamedTuple{forward, inverse}

Return how the axis `plot` is drawn in places a setting, and back: `log10` and `exp10` on a
logarithmic axis, `identity` and `identity` on a linear one.
"""
function _setting_scale(plot)
    func = Makie.transform_func(plot)
    forward = func isa Tuple ? first(func) : identity
    return (; forward, inverse=Makie.inverse_transform(forward))
end

"""
    _sweep_names(names, ngroups::Integer) -> Vector{String}

Return each group's name: `names` as given, any collection of them, a tuple included, or
`group 1`, `group 2`, … where it is `nothing`.

Throws `DimensionMismatch` for names with not one per group, and `ArgumentError` for a
single name, a string, where a collection of them is expected.
"""
_sweep_names(::Nothing, ngroups::Integer) = ["group $k" for k in 1:ngroups]
function _sweep_names(names::AbstractString, ::Integer)
    return throw(
        ArgumentError(
            "names is $(repr(names)), a single name; expected one name per group, " *
            "such as [$(repr(names))]",
        ),
    )
end
function _sweep_names(names, ngroups::Integer)
    length(names) == ngroups || throw(
        DimensionMismatch(
            "$(length(names)) names for $ngroups groups of answers; " *
            "expected one name per column",
        ),
    )
    return String[string(name) for name in names]
end

"""
    _sweep_bottom(answers::AbstractMatrix, limits::AbstractVector) -> Float64

Return the height a crossing's dotted line goes down to: a little below the lowest of the
finite answers and limits, `0` where there is none.
"""
function _sweep_bottom(answers::AbstractMatrix, limits::AbstractVector)
    values = [filter(isfinite, vec(answers)); filter(isfinite, limits)]
    isempty(values) && return 0.0
    low, high = extrema(values)
    return low - 0.05 * max(high - low, abs(low), 1.0)
end

"""
    Makie.args_preferred_axis(::Type{<:SweepPlot}, settings, answers)

Let `sweepplot(settings, answers)` draw into a 2D `Axis`.
"""
Makie.args_preferred_axis(::Type{<:SweepPlot}, settings, answers) = Makie.Axis

function sweepplot(
    settings::AbstractVector{<:Real},
    answers::AbstractVecOrMat{<:Real};
    figure=(;),
    axis=(;),
    kwargs...,
)
    fig = Makie.Figure(; figure...)
    ax, plot = _sweepplot_in!(Makie.GridLayout(fig[1, 1]), axis, settings, answers, kwargs)
    return Makie.FigureAxisPlot(fig, ax, plot)
end

function sweepplot(
    position::Makie.GridPosition,
    settings::AbstractVector{<:Real},
    answers::AbstractVecOrMat{<:Real};
    axis=(;),
    kwargs...,
)
    layout = Makie.GridLayout(position)
    return Makie.AxisPlot(_sweepplot_in!(layout, axis, settings, answers, kwargs)...)
end

"""
    _sweepplot_in!(layout, axis, settings, answers, attributes) -> Tuple

Draw a sweep in `layout`: an axis with the attributes `axis` in its first cell, labelled by
`label` across and the quantity up, reaching down to where the crossings' lines end, and the
legend of the groups in the cell to its right where it is shown. Return the axis and the
plot.
"""
function _sweepplot_in!(layout, axis, settings, answers, attributes)
    quantity = get(attributes, :quantity, nothing)
    _check_quantity(quantity)
    label = get(attributes, :label, "")
    ylabel = quantity === nothing ? "" : "$(quantity.label) ($(quantity.unit))"
    ax = Makie.Axis(layout[1, 1]; xlabel=label, ylabel, axis...)
    plot = sweepplot!(
        ax,
        settings,
        answers;
        (; (k => v for (k, v) in pairs(attributes) if k !== :label)...)...,
    )
    Makie.ylims!(ax; low=plot.sweep_bottom[])
    names = Makie.to_value(plot.names)
    count = size(_answer_matrix(answers), 2)
    shown = something(
        plot.legend[], names !== nothing && count <= _STYLE.legend_max_entries
    )
    if shown
        palette = _group_colors()
        elements = [
            [
                Makie.LineElement(; color, linewidth=_STYLE.legend_line_width),
                Makie.MarkerElement(; color, marker=:circle, markersize=_STYLE.markersize),
            ] for color in (palette[mod1(k, length(palette))] for k in 1:count)
        ]
        Makie.Legend(layout[1, 2], elements, _sweep_names(names, count))
    end
    return ax, plot
end
