# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# A sweep: one answer per run against the setting the runs differ in, drawn by Makie, the
# crossings of a limit from `data/sweeps/crossings.jl`.

"""
    sweepplot(settings, answers; names=nothing, answer=:peak, quantity=nothing,
              level_quantity=nothing, label="", limits=nothing, <keyword arguments>)
    sweepplot(position::GridPosition, settings, answers; <keyword arguments>)
    sweepplot!(axis, settings, answers; <keyword arguments>)

Draw a sweep: several runs that differ in one setting, such as a sink's heat transfer, each
giving one answer per group, such as a block's peak temperature; the setting across,
labelled `label`, or by `level_quantity` where `label` is empty, the answer up, labelled by
`quantity`. Each group is a marker per run and
a line through them, in the runs' order of setting, in the group colours. `sweepplot`
returns the figure, the axis and the plot, with a legend of the groups to the right;
given a `position`, such as `figure[1, 2]`, it draws there and returns the axis and the
plot. `sweepplot!` draws into an existing axis and returns the plot, with no label, which
is the axis's own, adding its groups to the key of an axis a figure made, and drawing none
beside an axis of the caller's.

- `settings` holds each run's setting, in the figure's `units` of `level_quantity`, such as
  a fan's speed in rpm, or plain numbers where it is `nothing`. `answers` holds each run's
  answer, a vector for one group or a matrix, a row per run and a column per group, in the
  figure's `units` of `quantity`, as [`Quantity`](@ref) says: `:plot`, the default, a
  temperature in °C, or `:engine`, in K, left out by `sweepplot!` in an axis that holds
  plots already, theirs; or plain numbers where `quantity` is `nothing`.
  The limits are in the same unit, and the axis and the limits written are labelled with
  it. A run whose setting or answer is not finite is not drawn, and its group's line joins
  the runs on either side.
- `names` names the groups, one per column, a vector or a tuple; the legend shows them
  where they are given and no more than the package's style allows a legend, ten, unless
  `legend` set to `true` or `false` decides.
- `limits` maps a group's name to its limits by answer, `answer` naming which applies to
  these numbers: `Dict("/GPU" => (peak=95,), "/HBM*" => (peak=85,))`, a `*` standing for
  any characters, as [`rankplot`](@ref) takes them. Each limit is a dotted line, written
  once for the groups that share it.
- **Where a line crosses its limit**, passing from one side to the other, the crossing is a
  hollow dot on the limit, with a dotted line from it down to the bottom of the axis, its
  setting written there with the unit and the digits of `level_quantity`, `1690 rpm` for
  a fan at 1692 rpm, or as a plain number. The setting is estimated on the line as drawn
  between the two runs on either side, straight in the logarithm of the setting on a
  logarithmic axis; a line that crosses back is marked at each crossing. A run exactly on the limit is a crossing
  where the line goes on to the other side; one that touches the limit and turns back, or
  starts or ends on it, is not.

A logarithmic axis for the setting is Makie's: `axis=(xscale=log10,)`.

`plot.crossings[]` holds each group's crossings, a vector of settings per group, and
`plot.sweep_bottom[]` the height the dotted lines go down to, which `sweepplot` gives its
axis as the bottom.

# Errors

- `DimensionMismatch` for `answers` with not one row per setting, and `names` with not one
  per group.
- `ArgumentError` for a `quantity` or a `level_quantity` that is not a
  [`Quantity`](@ref), `units` neither
  `:plot` nor `:engine`, `names` given as one string, and `limits` as [`rankplot`](@ref)
  refuses them.

# Examples
```jldoctest
julia> using CalvanaPlots; using CalvanaPlots: Quantity, TEMPERATURE

julia> settings = [0.5, 1.0, 2.0, 4.0];  # a sink's heat transfer, in W/K

julia> peaks = [118.0 101.0; 104.0 92.0; 91.0 83.5; 81.5 76.5];  # in °C

julia> transfer = Quantity(:heat_transfer; label="Sink heat transfer", unit="W/K");

julia> figure, axis, plot = sweepplot(settings, peaks; names=["/GPU", "/CPU"],
           quantity=TEMPERATURE, level_quantity=transfer, limits=Dict("*" => (peak=95,)));

julia> plot.crossings[]  # each group's settings at its limit: the CPU's lies before 1 W/K
2-element Vector{Vector{Float64}}:
 [1.6923076923076923]
 [0.8333333333333333]

julia> axis.xlabel[]
"Sink heat transfer (W/K)"
```
"""
Makie.@recipe SweepPlot (settings, answers) begin
    "Each group's name, one per column of the answers, or `nothing`."
    names = nothing
    "The name of the answer the limits are looked up by, such as `:peak`."
    answer = :peak
    "The `Quantity` the answers are shown as, or `nothing` for plain numbers."
    quantity = nothing
    "The `Quantity` of the settings across, or `nothing` for plain numbers."
    level_quantity = nothing
    "The units the answers and settings are in and shown in: `:plot` or `:engine`."
    units = :plot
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
    _check_quantity(Makie.to_value(plot.quantity))
    _check_quantity(Makie.to_value(plot.level_quantity), :level_quantity)
    quantity = _in_units(Makie.to_value(plot.quantity), Makie.to_value(plot.units))
    level = _in_units(Makie.to_value(plot.level_quantity), Makie.to_value(plot.units))
    names = _given_names(Makie.to_value(plot.names), size(answers, 2), "group")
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
        color = _group_color(palette, k)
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
    # The limits are written at the largest setting drawn, whatever its sign; with no
    # setting drawn there is nowhere to write them.
    right = maximum(x -> isfinite(x) ? Float64(x) : -Inf, settings; init=(-Inf))
    written = isfinite(right) ? shown : Float64[]
    Makie.text!(
        plot,
        [Makie.Point2f(right, limit) for limit in written];
        text=["limit $(_value_text(limit, quantity))" for limit in written],
        align=(:right, :bottom),
        offset=(0, 2),
        fontsize=plot.name_fontsize,
        inspectable=false,
    )

    for (k, xs) in enumerate(crossings)
        isempty(xs) && continue
        color = _group_color(palette, k)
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
            text=[_value_text(x, level) for x in xs],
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

function sweepplot!(
    axis::Makie.Axis,
    settings::AbstractVector{<:Real},
    answers::AbstractVecOrMat{<:Real};
    kwargs...,
)
    _check_legend(get(kwargs, :legend, nothing))
    attributes = Dict{Symbol,Any}(kwargs)
    attributes[:units] = _joined_units(axis, get(attributes, :units, nothing))
    plot = Makie.plot!(axis, SweepPlot((settings, answers), attributes))
    _keyed(axis) && _refresh_key!(axis)
    return plot
end

function sweepplot(
    settings::AbstractVector{<:Real},
    answers::AbstractVecOrMat{<:Real};
    figure=(;),
    kwargs...,
)
    return _figure_form(_sweepplot_in!, figure, settings, answers; kwargs...)
end

function sweepplot(
    position::Makie.GridPosition,
    settings::AbstractVector{<:Real},
    answers::AbstractVecOrMat{<:Real};
    kwargs...,
)
    return _position_form(_sweepplot_in!, position, settings, answers; kwargs...)
end

"""
    _sweepplot_in!(position, settings, answers; axis=(;), label="", attributes...) -> Tuple

Draw a sweep at `position`: an axis with the attributes `axis`, labelled across by `label`,
or by the settings' quantity where `label` is empty, and up by the answers' quantity,
reaching down to where the crossings' lines end, and the legend of the groups as its key
where it is shown. Return the axis and the plot.
"""
function _sweepplot_in!(position, settings, answers; axis=(;), label="", attributes...)
    units = something(get(attributes, :units, nothing), :plot)
    shown = map((:quantity, :level_quantity)) do name
        _check_quantity(get(attributes, name, nothing), name)
        return _in_units(get(attributes, name, nothing), units)
    end
    xlabel = isempty(label) ? _axis_label(last(shown)) : label
    ax = Makie.Axis(position; xlabel, ylabel=_axis_label(first(shown)), axis...)
    plot = sweepplot!(ax, settings, answers; attributes...)
    Makie.ylims!(ax; low=plot.sweep_bottom[])
    _refresh_key!(ax)
    return ax, plot
end

"""
    _add_to_key!(parts, plot::SweepPlot, axis)

Add to the key of `axis` the groups of `plot`, each by its line and dot, where they are
shown, as [`_shows_legend`](@ref) decides for named groups; groups with no name are not
added unless `legend` is `true`.
"""
function _add_to_key!(parts, plot::SweepPlot, axis)
    names = Makie.to_value(plot.names)
    count = size(_answer_matrix(Makie.to_value(plot.answers)), 2)
    legend = Makie.to_value(plot.legend)
    _check_legend(legend)
    # A sweep of unnamed groups draws no legend unless asked for.
    shown = names === nothing ? legend === true : _shows_legend(legend, count)
    shown || return nothing
    palette = _group_colors()
    for (k, label) in enumerate(_given_names(names, count, "group"))
        color = _group_color(palette, k)
        push!(
            parts.elements,
            [
                Makie.LineElement(; color, linewidth=_STYLE.legend_line_width),
                Makie.MarkerElement(; color, marker=:circle, markersize=_STYLE.markersize),
            ],
        )
        push!(parts.labels, label)
    end
    return nothing
end
