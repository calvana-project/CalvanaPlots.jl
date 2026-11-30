# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# A ranking of groups, one row each, its values as dots on one axis, drawn by Makie from what
# `data/ranks/` computes.

"""
    rankplot(names, values; dots=nothing, quantity=nothing, limits=nothing, sort=nothing,
             <keyword arguments>)
    rankplot(run::ChipRun[, selection]; quantity=TEMPERATURE, reduction=nothing,
             dots=[:average, :peak], limits=nothing, sort=nothing, <keyword arguments>)
    rankplot!(axis, args...; <keyword arguments>)

Draw one row per group, its name on the left and its values as dots on one axis, joined by a
line, the rows ranked. `rankplot` returns the figure, the axis and the plot, with a legend
of the dots and limits to the right; `rankplot!` draws into an existing axis and returns
the plot.

- From plain numbers, `names` names the rows and `values` holds a vector, one dot a row, or
  a matrix, a row each, one column per dot, named by `dots`.
- From a `run`, the rows are the groups `selection` names, as [`groupplot`](@ref) takes it,
  or the *Nodes* that part the chip. Each group's line over the run, reduced as `groupplot`
  reduces it, gives its dots: `:peak`, the line's worst, its highest, or its lowest for a
  quantity worse lower; `:average`, its mean over the run's *Steps*; `:last`, its last value.

# Limits and order

`limits` maps a row's name or path to its limits by dot, in the unit the values are shown
in: `Dict("/GPU" => (peak=95, average=85), "/HBM*" => (peak=85,))`, a `*` standing for any
characters; an exact name wins over a pattern, a longer pattern over a shorter one, and a
key naming no row is warned about. Each limit is a dotted mark on its row, topped by its
dot's marker.

`sort` orders the rows, top first: `:margin`, the least room to a limit first, each row's
the least of its dots' against their own limits, a row with none last; a dot's name, the
worst value of that dot first, by the quantity's `worse`; `:given`, the order given. Left
out, `:margin` where limits are given; `:given` for a quantity with no way that is worse;
otherwise `:peak` where it is a dot, the first dot where it is not.

# Two runs compared

A second call into an axis that holds a ranking draws its dots on the rows of the same
names, a little below the first's, translucent, joined by a dashed line, as a run compared
against, and named in the legend by `label`, `"previous run"` where none is given; a row the
first ranking does not have is left out, with a warning.

# Errors

- `ArgumentError` for a `quantity` that is not a [`Quantity`](@ref), a dot a run does not
  give, a `sort` that is none of those above, a limit that is not a `NamedTuple`, a run's
  `quantity` that is neither a temperature nor a power, and a *Tile* number the chip does
  not hold.
- `DimensionMismatch` for `values` with not one row per name, and `dots` with not one name
  per column.

# Examples
```jldoctest
julia> using CalvanaPlots

julia> names = ["GPU", "HBM0", "IO"];

julia> values = [71.0 92.0; 80.5 84.0; 48.0 55.0];  # average and peak, in °C

julia> limits = Dict("GPU" => (peak=95,), "HBM0" => (peak=85,), "IO" => (peak=90,));

julia> figure, axis, plot = rankplot(names, values; dots=[:average, :peak], limits);

julia> plot.order[]  # HBM0 first: 1 K below its limit, where the hotter GPU has 3
3-element Vector{Int64}:
 2
 1
 3
```
"""
Makie.@recipe RankPlot (names, values) begin
    "The name of each dot, one per column of `values`."
    dots = Symbol[]
    "The `Quantity` the values are shown as, or `nothing` for plain numbers."
    quantity = nothing
    "Each row's limit on each dot, a matrix as `values`, `NaN` for none."
    limits = nothing
    "The height each row is drawn at, one per row."
    positions = Float64[]
    "The rows in the order they are ranked, top first."
    order = Int[]
    "Whether the dots are a run compared against, drawn translucent with a dashed line."
    compared = false
    "The name of a run compared against, in the legend."
    label = "previous run"
    "The colour of the dots and their line."
    color = nothing
    "The size of a dot."
    markersize = _STYLE.rankplot.markersize
    "The width of the line joining a row's dots."
    linewidth = _STYLE.line_width
end

"""
    Makie.plot!(plot::RankPlot)

Draw a [`rankplot`](@ref): each row's dots, joined by a line, each dot's marker the style's
for its name, and each limit as a dotted mark topped by its dot's marker.
"""
function Makie.plot!(plot::RankPlot)
    values = Makie.to_value(plot.values)
    positions = Makie.to_value(plot.positions)
    dots = Makie.to_value(plot.dots)
    compared = Makie.to_value(plot.compared)
    base = Makie.to_color(something(Makie.to_value(plot.color), first(_group_colors())))
    color = compared ? Makie.RGBAf(Makie.RGBf(base), _STYLE.compared_alpha) : base
    joins = Makie.Point2f[]
    for row in axes(values, 1)
        finite = filter(isfinite, view(values, row, :))
        length(finite) >= 2 || continue
        append!(
            joins,
            (
                Makie.Point2f(minimum(finite), positions[row]),
                Makie.Point2f(maximum(finite), positions[row]),
            ),
        )
    end
    Makie.linesegments!(
        plot,
        joins;
        color,
        linewidth=plot.linewidth,
        linestyle=compared ? _STYLE.compared_linestyle : :solid,
        inspectable=false,
    )
    for (column, dot) in enumerate(dots)
        (; marker, filled) = _rank_dot_look(dot)
        points = [
            Makie.Point2f(values[row, column], positions[row]) for
            row in axes(values, 1) if isfinite(values[row, column])
        ]
        Makie.scatter!(
            plot,
            points;
            marker,
            markersize=plot.markersize,
            color=filled ? color : Makie.RGBAf(1, 1, 1, 1),
            strokecolor=color,
            strokewidth=filled ? 0 : 1.5,
        )
    end
    limits = Makie.to_value(plot.limits)
    limits === nothing || compared || _plot_rank_limits!(plot, limits, positions, dots)
    return plot
end

"""
    _rank_dot_look(dot::Symbol) -> @NamedTuple{marker::Symbol, filled::Bool}

Return the marker the style gives a dot named `dot`, and whether it is filled.
"""
_rank_dot_look(dot::Symbol) = get(_STYLE.rankplot.dots, dot, _STYLE.rankplot.other_dot)

"""
    _plot_rank_limits!(plot::RankPlot, limits, positions, dots)

Draw each finite limit as a dotted mark across its row, topped by its dot's marker, in the
style's colour for a limit.
"""
function _plot_rank_limits!(plot, limits, positions, dots)
    half = _STYLE.rankplot.limit_height
    for (column, dot) in enumerate(dots)
        rows = [row for row in axes(limits, 1) if isfinite(limits[row, column])]
        isempty(rows) && continue
        marks = [
            point for row in rows for point in (
                Makie.Point2f(limits[row, column], positions[row] - half),
                Makie.Point2f(limits[row, column], positions[row] + half),
            )
        ]
        Makie.linesegments!(
            plot,
            marks;
            color=_STYLE.limit_color,
            linestyle=_STYLE.limit_linestyle,
            linewidth=_STYLE.line_width,
            inspectable=false,
        )
        (; marker, filled) = _rank_dot_look(dot)
        Makie.scatter!(
            plot,
            [Makie.Point2f(limits[row, column], positions[row] + half) for row in rows];
            marker,
            markersize=_STYLE.rankplot.limit_markersize,
            color=filled ? _STYLE.limit_color : Makie.RGBAf(1, 1, 1, 1),
            strokecolor=_STYLE.limit_color,
            strokewidth=filled ? 0 : 1.2,
            inspectable=false,
        )
    end
    return nothing
end

function rankplot(
    names::AbstractVector, values::AbstractVecOrMat{<:Real}; figure=(;), axis=(;), kwargs...
)
    return _rank_figure(figure, axis, names, values; kwargs...)
end

function rankplot(run::ChipRun, selection=nothing; figure=(;), axis=(;), kwargs...)
    return _rank_figure(figure, axis, run, selection; kwargs...)
end

"""
    rankplot!(axis, names, values; <keyword arguments>)
    rankplot!(axis, run::ChipRun[, selection]; <keyword arguments>)

Draw a [`rankplot`](@ref) into `axis` and return the plot; into an axis that holds a ranking,
as a run compared against, on its rows.
"""
function rankplot!(
    axis::Makie.Axis,
    names::AbstractVector,
    values::AbstractVecOrMat{<:Real};
    dots=nothing,
    quantity=nothing,
    limits=nothing,
    sort=nothing,
    kwargs...,
)
    _check_quantity(quantity)
    matrix = values isa AbstractVector ? reshape(values, :, 1) : values
    size(matrix, 1) == length(names) || throw(
        DimensionMismatch(
            "$(size(matrix, 1)) rows of values for $(length(names)) names; " *
            "expected one row per name",
        ),
    )
    dots = something(dots, [Symbol("value", column) for column in axes(matrix, 2)])
    length(dots) == size(matrix, 2) || throw(
        DimensionMismatch(
            "$(length(dots)) dots for $(size(matrix, 2)) columns of values; " *
            "expected one dot per column",
        ),
    )
    names = String.(string.(names))
    shown = Float64.(matrix)
    return _plot_ranks!(axis, names, names, shown, dots, quantity, limits, sort, kwargs)
end

function rankplot!(
    axis::Makie.Axis,
    run::ChipRun,
    selection=nothing;
    quantity::Quantity=TEMPERATURE,
    reduction=nothing,
    dots=[:average, :peak],
    limits=nothing,
    sort=nothing,
    kwargs...,
)
    (; names, paths, values) = _run_rank_values(run, selection, quantity, reduction, dots)
    shown = reshape(_to_shown_unit!(vec(copy(values)), quantity), size(values))
    return _plot_ranks!(
        axis, names, paths, shown, collect(dots), quantity, limits, sort, kwargs
    )
end

"""
    _plot_ranks!(axis, names, paths, values, dots, quantity, limits, sort, attributes)
        -> RankPlot

Draw the rows of `values`, in the unit shown, into `axis`: ranked, with their limits and the
axis's names and label, where `axis` holds no ranking; on the rows of the same names, as a
run compared against, where it holds one.
"""
function _plot_ranks!(axis, names, paths, values, dots, quantity, limits, sort, attributes)
    earlier = [plot for plot in axis.scene.plots if plot isa RankPlot]
    if !isempty(earlier)
        first_ranking = first(earlier)
        row_of = Dict(
            zip(
                Makie.to_value(first_ranking.names), Makie.to_value(first_ranking.positions)
            ),
        )
        missing_rows = setdiff(names, keys(row_of))
        isempty(missing_rows) ||
            @warn "rows the ranking does not have are left out: $(join(missing_rows, ", "))"
        kept = [row for row in eachindex(names) if haskey(row_of, names[row])]
        compared = Dict{Symbol,Any}(attributes)
        compared[:dots] = dots
        compared[:quantity] = quantity
        dodge = _STYLE.rankplot.compared_dodge
        compared[:positions] = [row_of[names[row]] - dodge for row in kept]
        compared[:compared] = true
        plot = Makie.plot!(axis, RankPlot((names[kept], values[kept, :]), compared))
        haskey(_RANK_LEGENDS, axis) && _rank_legend!(axis, first(_RANK_LEGENDS[axis]))
        return plot
    end
    worse = quantity === nothing ? :none : quantity.worse
    found = _row_limits(limits, names, paths, dots)
    margins = _row_margins(values, found, worse)
    order = _rank_order(
        values, margins, dots, something(sort, _default_sort(limits, dots, worse)), worse
    )
    positions = zeros(length(names))
    for (rank, row) in enumerate(order)
        positions[row] = length(names) - rank + 1
    end
    given = Dict{Symbol,Any}(attributes)
    given[:dots] = dots
    given[:quantity] = quantity
    given[:limits] = limits === nothing ? nothing : found
    given[:positions] = positions
    given[:order] = order
    plot = Makie.plot!(axis, RankPlot((names, values), given))
    axis.yticks = (positions, names)
    isempty(axis.xlabel[]) &&
        quantity !== nothing &&
        (axis.xlabel = "$(quantity.label) ($(quantity.unit))")
    return plot
end

"""
    _rank_figure(figure, axis, args...; kwargs...) -> Makie.FigureAxisPlot

Make a figure with the attributes `figure`, an axis in its first cell with the attributes
`axis`, draw `rankplot!` there, and put the legend of its dots and limits to the right.
"""
function _rank_figure(figure, axis, args...; kwargs...)
    fig = Makie.Figure(; figure...)
    ax = Makie.Axis(fig[1, 1]; axis...)
    plot = rankplot!(ax, args...; kwargs...)
    _rank_legend!(ax, fig[1, 2])
    return Makie.FigureAxisPlot(fig, ax, plot)
end

"""
    _RANK_LEGENDS

The legend a figure made for the ranking in each axis, with the position it stands at, so
that a run compared against, drawn later, joins it. An entry goes with its axis.
"""
const _RANK_LEGENDS = WeakKeyDict{Makie.Axis,Any}()

"""
    _rank_legend!(axis, position)

Put at `position` a legend of the rankings in `axis`, in place of the one there: each dot of
the first by its marker, each limit it draws by its dotted mark and its dot's marker, and
each run compared against by its translucent dot and dashed line, named by its `label`.
"""
function _rank_legend!(axis, position)
    rankings = [plot for plot in axis.scene.plots if plot isa RankPlot]
    isempty(rankings) && return nothing
    old = get(_RANK_LEGENDS, axis, nothing)
    old === nothing || delete!(last(old))
    plot = first(rankings)
    color = Makie.to_color(something(Makie.to_value(plot.color), first(_group_colors())))
    dots = Makie.to_value(plot.dots)
    elements, labels = Any[], String[]
    for dot in dots
        (; marker, filled) = _rank_dot_look(dot)
        push!(
            elements,
            Makie.MarkerElement(;
                marker,
                color=filled ? color : Makie.RGBAf(1, 1, 1, 1),
                strokecolor=color,
                strokewidth=filled ? 0 : 1.5,
            ),
        )
        push!(labels, string(dot))
    end
    limits = Makie.to_value(plot.limits)
    if limits !== nothing
        for (column, dot) in enumerate(dots)
            any(isfinite, view(limits, :, column)) || continue
            (; marker, filled) = _rank_dot_look(dot)
            push!(
                elements,
                [
                    Makie.LineElement(;
                        color=_STYLE.limit_color, linestyle=_STYLE.limit_linestyle
                    ),
                    Makie.MarkerElement(;
                        marker,
                        markersize=_STYLE.rankplot.limit_markersize,
                        color=filled ? _STYLE.limit_color : Makie.RGBAf(1, 1, 1, 1),
                        strokecolor=_STYLE.limit_color,
                        strokewidth=filled ? 0 : 1.2,
                    ),
                ],
            )
            push!(labels, "$dot limit")
        end
    end
    for compared in rankings[2:end]
        faint = Makie.RGBAf(Makie.RGBf(color), _STYLE.compared_alpha)
        push!(
            elements,
            [
                Makie.LineElement(; color=faint, linestyle=_STYLE.compared_linestyle),
                Makie.MarkerElement(; marker=:circle, color=faint),
            ],
        )
        push!(labels, Makie.to_value(compared.label))
    end
    _RANK_LEGENDS[axis] = (position, Makie.Legend(position, elements, labels))
    return nothing
end
