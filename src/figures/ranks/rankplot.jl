# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# A ranking of groups, one row each, its values as dots on one axis, drawn by Makie from
# what `data/ranks/` computes.

"""
    rankplot(names, values; dots=nothing, quantity=nothing, limits=nothing, sort=nothing,
             reference=nothing, <keyword arguments>)
    rankplot(run::ChipRun[, selection]; quantity=TEMPERATURE, units=:plot,
             reduction=nothing, dots=[:average, :peak], limits=nothing, sort=nothing,
             <keyword arguments>)
    rankplot(position::GridPosition, args...; <keyword arguments>)
    rankplot!(axis, args...; <keyword arguments>)

Draw one row per group, its name on the left and its values as dots on one axis, joined by a
line, the rows ranked. `rankplot` returns the figure, the axis and the plot, with a legend
of the dots and limits to the right, shown while it has no more than
$(_STYLE.legend_max_entries) entries, or as `legend`, `true` or `false`, decides, and below
the axis past that; given a `position`, such as `figure[1, 2]`, it draws there and returns
the axis and the plot; `rankplot!` draws into an existing axis and returns the plot, adding
to the key of an axis a figure made, and drawing none beside an axis of the caller's. The
rows' names are written on the axis's ticks where the axis has no ticks of its own.

# Dots

- From a `run`, the rows are the groups `selection` names, as [`groupplot`](@ref) takes it,
  or the *Nodes* that part the chip, and the dots are moments of each group's line over the
  run's *Steps*, reduced as `groupplot` reduces it, the run's start left out: `:peak`, the
  line's largest value; `:trough`, its smallest; `:average`, its mean; `:last`, its last
  value; `:total_peak`, its value at the *Step* where the groups' total is largest, for a
  quantity that adds up, such as power. `dots` chooses among them.
- From plain numbers, `names` names the rows and `values` holds a vector, one dot a row, or
  a matrix, a row each, one column per dot. The dots are what the columns are, named by
  `dots` with any names, `:value1`, `:value2`, … where none are given:
  `rankplot(names, [p50 p95 peak]; dots=[:p50, :p95, :peak])`.
- The figure works in `units`, as [`Quantity`](@ref) says: `:plot`, the default, a
  temperature in °C, or `:engine`, in K; left out by `rankplot!` in an axis that holds
  plots already, theirs. The values given, `reference` and `limits` are in that unit of
  `quantity`, and the axis is labelled with it; a run's values are converted into it
  before they are reduced.

`:peak`, `:average` and `:last` take the style's markers, the average hollow, and `:low` and
`:high` the style's colours for a setting low and high, which [`tornadoplot`](@ref) draws. A
dot of any other name takes, in turn, a filled marker no dot of the style's in the ranking
has; past the style's last such marker, they repeat. Every dot with no colour of the
style's, and the line joining a row's dots, are drawn in `color`, the first group colour
where none is given. A value that is not finite is not drawn.

`reference`, a value in the figure's units, such as the answer every row is measured
against, is drawn as one dotted line across all the rows, in `color`, and named in the
legend by `reference_label`, `"reference"` where none is given; a reference that is not
finite is neither drawn nor named.

# Limits and order

`limits` maps a row's name or path to its limits by dot, in the figure's units, each limit
naming the dot it is for: `Dict("/GPU" => (peak=95, average=85), "/HBM*" =>
(peak=85,))`, a `*` standing for any characters. Where several keys name a row, an exact
name wins over a pattern, a longer key over a shorter one, and between two of the same
length, the first by its text. A key naming no row, and a limit on a dot the ranking does
not have, are warned about. Each limit is a dotted mark on its row, topped by its dot's
marker.

`sort` orders the rows, top first:

- `:margin`: the least room to a limit first. A row's margin is the least room any of its
  dots leaves to its own limit: below a `:peak` limit, a ceiling; above a `:trough` limit, a
  floor; and below the limit of any other dot, or above it for a quantity worse lower. A
  dot with no value or no limit takes no part, and a row with no such dot goes last.
- a dot's name, such as `:peak`: the worst value of that dot first, by the quantity's
  `worse`.
- `:given`: the order given.

Left out, it is `:margin` where limits are given; `:given` for a quantity with no way that
is worse; otherwise `:peak` where it is a dot, and the first dot where it is not.

# Two runs compared

A second call into an axis that holds a ranking draws its dots on the rows of the same
names, a little below the first's, a third further below, translucent, joined by a dashed
line, as a run compared against, and named in the legend by `label`, `"previous run"` where
none is given. It takes the first ranking's rows, limits and order: a row the first does not
have is left out, and limits or a `sort` given are not used, each with a warning; a
`reference` given is not drawn.

# Errors

- `ArgumentError` for a `quantity` that is not a [`Quantity`](@ref), or none for a run, a
  dot a run does not give, `:total_peak` of a quantity that does not add up, a `sort` that
  is none of those above, `limits` that are not a dictionary from names to limits, limits
  of a key that are not a `NamedTuple`, a limit that is not a number, a run's `quantity`
  that is neither a temperature nor a power, a *Tile* number the chip does not hold, and a
  `legend` neither `true`, `false` nor `nothing`.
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
    "The units the values are in and shown in: `:plot`, the quantity's unit, or `:engine`."
    units = :plot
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
    "The colour of the dots and their line, and of the reference."
    color = nothing
    "A value drawn as one dotted line across all the rows, or `nothing`."
    reference = nothing
    "The name of the reference, in the legend."
    reference_label = "reference"
    "Whether the legend is shown; `nothing`, while it has no more entries than the style's."
    legend = nothing
    "The size of a dot."
    markersize = _STYLE.rankplot.markersize
    "The width of the line joining a row's dots."
    linewidth = _STYLE.line_width
end

"""
    Makie.plot!(plot::RankPlot)

Draw a [`rankplot`](@ref): each row's dots, joined by a line, each dot's marker the style's
for its name, each limit as a dotted mark topped by its dot's marker, and the reference as a
dotted line across the rows.
"""
function Makie.plot!(plot::RankPlot)
    values = Makie.to_value(plot.values)
    positions = Makie.to_value(plot.positions)
    dots = Makie.to_value(plot.dots)
    compared = Makie.to_value(plot.compared)
    base = _ranking_color(plot)
    color = compared ? _faint(base) : base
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
        points = [
            Makie.Point2f(values[row, column], positions[row]) for
            row in axes(values, 1) if isfinite(values[row, column])
        ]
        dot_color = _dot_color(dot, base)
        Makie.scatter!(
            plot,
            points;
            markersize=plot.markersize,
            _dot_marks(
                dot,
                dots,
                compared ? _faint(dot_color) : dot_color,
                _STYLE.rankplot.dot_strokewidth,
            )...,
        )
    end
    limits = Makie.to_value(plot.limits)
    limits === nothing || compared || _plot_rank_limits!(plot, limits, positions, dots)
    reference = Makie.to_value(plot.reference)
    if _draws_reference(plot) && !compared
        Makie.vlines!(
            plot,
            [reference];
            color=base,
            linestyle=_STYLE.reference_linestyle,
            linewidth=_STYLE.line_width,
            inspectable=false,
        )
    end
    return plot
end

"""
    _draws_reference(plot::RankPlot) -> Bool

Return whether `plot` has a reference to draw: one given, and finite.
"""
function _draws_reference(plot)
    reference = Makie.to_value(plot.reference)
    return reference !== nothing && isfinite(reference)
end

"""
    _ranking_color(plot::RankPlot) -> Makie.RGBAf

Return the colour `plot` is drawn in: its `color`, or the first group colour where it has
none.
"""
function _ranking_color(plot)
    color = Makie.to_value(plot.color)
    return color === nothing ? _group_color(_group_colors(), 1) : Makie.to_color(color)
end

"""
    _faint(color) -> Makie.RGBAf

Return `color` as a run compared against is drawn, translucent.
"""
_faint(color) = Makie.RGBAf(Makie.RGBf(color), _STYLE.compared_alpha)

"""
    _dot_color(dot::Symbol, color) -> Makie.RGBAf

Return the colour of a dot named `dot`: the style's own for it, where it has one, and
`color` otherwise.
"""
function _dot_color(dot::Symbol, color)
    look = get(_STYLE.rankplot.dots, dot, (;))
    return haskey(look, :color) ? Makie.to_color(look.color) : Makie.to_color(color)
end

"""
    _rank_dot_look(dot::Symbol, dots) -> @NamedTuple{marker::Symbol, filled::Bool}

Return the marker the style gives a dot named `dot`, among `dots`, and whether it is
filled: the style's own for `:peak`, `:average` and `:last`; for a dot of another name, a
filled marker of the style's others no filled dot of the style's in `dots` has, taken in
turn by its place among such dots, so that none looks like another while the style has
markers left, and repeating past its last.
"""
function _rank_dot_look(dot::Symbol, dots)
    looks = _STYLE.rankplot.dots
    haskey(looks, dot) && return looks[dot]
    taken = [
        looks[name].marker for name in dots if haskey(looks, name) && looks[name].filled
    ]
    markers = [marker for marker in _STYLE.rankplot.other_dots if marker ∉ taken]
    others = [name for name in dots if !haskey(looks, name)]
    turn = something(findfirst(==(dot), others), 1)
    return (; marker=markers[mod1(turn, length(markers))], filled=true)
end

"""
    _dot_marks(dot::Symbol, dots, color, strokewidth)
        -> @NamedTuple{marker::Symbol, color, strokecolor, strokewidth}

Return the attributes of a marker for a dot named `dot`, among `dots`, drawn in `color`: its
marker, filled with `color`, or, for a hollow one, filled with the style's fill and edged in
`color` `strokewidth` wide.
"""
function _dot_marks(dot::Symbol, dots, color, strokewidth)
    (; marker, filled) = _rank_dot_look(dot, dots)
    filled && return (; marker, color, strokecolor=color, strokewidth=0)
    fill = Makie.to_color(_STYLE.rankplot.hollow_fill)
    return (; marker, color=fill, strokecolor=color, strokewidth)
end

"""
    _limit_marks(dot::Symbol, dots) -> NamedTuple

Return the attributes of the marker topping a limit on a dot named `dot`, among `dots`: the
dot's marker, in the style's colour for a limit.
"""
function _limit_marks(dot::Symbol, dots)
    return _dot_marks(
        dot, dots, Makie.to_color(_STYLE.limit_color), _STYLE.rankplot.limit_strokewidth
    )
end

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
        Makie.scatter!(
            plot,
            [Makie.Point2f(limits[row, column], positions[row] + half) for row in rows];
            markersize=_STYLE.rankplot.limit_markersize,
            inspectable=false,
            _limit_marks(dot, dots)...,
        )
    end
    return nothing
end

function rankplot(
    names::AbstractVector, values::AbstractVecOrMat{<:Real}; figure=(;), kwargs...
)
    return _figure_form(_rank_in!, figure, rankplot!, names, values; kwargs...)
end

function rankplot(run::ChipRun, selection=nothing; figure=(;), kwargs...)
    return _figure_form(_rank_in!, figure, rankplot!, run, selection; kwargs...)
end

"""
    rankplot!(axis, names, values; <keyword arguments>)
    rankplot!(axis, run::ChipRun[, selection]; <keyword arguments>)

Draw a [`rankplot`](@ref) into `axis` and return the plot; into an axis that holds a
ranking, as a run compared against, on its rows.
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
    names = String[string(name) for name in names]
    return _plot_ranks!(
        axis, names, names, Float64.(matrix), dots, quantity, limits, sort, kwargs
    )
end

function rankplot!(
    axis::Makie.Axis,
    run::ChipRun,
    selection=nothing;
    quantity=TEMPERATURE,
    units=nothing,
    reduction=nothing,
    dots=[:average, :peak],
    limits=nothing,
    sort=nothing,
    kwargs...,
)
    units = _joined_units(axis, units)
    _check_quantity(quantity)
    quantity === nothing &&
        throw(ArgumentError("a run's ranking needs a quantity, such as TEMPERATURE"))
    # Asserted for JET, which cannot narrow an untyped keyword through the checks above:
    # a Quantity by now, since `_check_quantity` leaves a Quantity or nothing, and nothing
    # threw.
    shown = _in_units(quantity::Quantity, units)
    (; names, paths, values) = _run_rank_values(run, selection, shown, reduction, dots)
    attributes = pairs((; kwargs..., units))
    return _plot_ranks!(
        axis, names, paths, values, collect(dots), quantity, limits, sort, attributes
    )
end

"""
    _plot_ranks!(axis, names, paths, values, dots, quantity, limits, sort, attributes)
        -> RankPlot

Draw the rows of `values`, in the units `attributes` names, or those of the plots in `axis`
where it names none, into `axis`: ranked, with their limits and the axis's names and label,
where `axis` holds no ranking; on the rows of the same names, as a run compared against,
where it holds one.
"""
function _plot_ranks!(axis, names, paths, values, dots, quantity, limits, sort, attributes)
    attributes = Dict{Symbol,Any}(attributes)
    attributes[:units] = _joined_units(axis, get(attributes, :units, nothing))
    _check_legend(get(attributes, :legend, nothing))
    shown = _in_units(quantity, attributes[:units])
    earlier = [plot for plot in axis.scene.plots if plot isa RankPlot]
    isempty(earlier) || return _plot_compared_ranks!(
        axis, earlier, names, values, dots, quantity, limits, sort, attributes
    )
    worse = _worse(quantity)
    found = _row_limits(limits, names, paths, dots)
    margins = _row_margins(values, found, dots, worse)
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
    _name_ticks!(axis, :yticks, (positions, names))
    _label_if_empty!(axis, :xlabel, _axis_label(shown))
    _keyed(axis) && _refresh_key!(axis)
    return plot
end

"""
    _plot_compared_ranks!(axis, earlier, names, values, dots, quantity, limits, sort,
                          attributes) -> RankPlot

Draw the rows of `values` into `axis` as a run compared against the rankings `earlier` drawn
there: on the first's rows of the same names, below those of the runs before, and in the
legend where the axis has one. A row the first ranking lacks is left out, and `limits` or a
`sort` given are not used, each with a warning.
"""
function _plot_compared_ranks!(
    axis, earlier, names, values, dots, quantity, limits, sort, attributes
)
    (limits === nothing && sort === nothing) ||
        @warn "a run compared against takes the ranking's limits and order; " *
            "the limits and the sort given are not used"
    first_ranking = first(earlier)
    row_of = Dict(
        zip(Makie.to_value(first_ranking.names), Makie.to_value(first_ranking.positions))
    )
    missing_rows = setdiff(names, keys(row_of))
    isempty(missing_rows) ||
        @warn "rows the ranking does not have are left out: $(join(missing_rows, ", "))"
    kept = [row for row in eachindex(names) if haskey(row_of, names[row])]
    given = Dict{Symbol,Any}(attributes)
    given[:dots] = dots
    given[:quantity] = quantity
    # Each run compared against a little further below its row than the one before.
    dodge = length(earlier) * _STYLE.rankplot.compared_dodge
    given[:positions] = [row_of[names[row]] - dodge for row in kept]
    given[:compared] = true
    plot = Makie.plot!(axis, RankPlot((names[kept], values[kept, :]), given))
    _keyed(axis) && _refresh_key!(axis)
    return plot
end

"""
    _rank_in!(position, draw!, args...; axis=(;), kwargs...) -> Tuple

Draw a ranking at `position`: an axis with the attributes `axis`, `draw!(axis, args...;
kwargs...)` there, `rankplot!` or a figure drawn as one, and the key of its dots and limits.
Return the axis and the plot.
"""
function _rank_in!(position, draw!, args...; axis=(;), kwargs...)
    ax = Makie.Axis(position; axis...)
    plot = draw!(ax, args...; kwargs...)
    _refresh_key!(ax)
    return ax, plot
end

function rankplot(position::Makie.GridPosition, args...; kwargs...)
    return _position_form(_rank_in!, position, rankplot!, args...; kwargs...)
end

"""
    _add_to_key!(parts, plot::RankPlot, axis)

Add to the key of `axis` the entries of `plot`, where the first ranking in the axis shows
its legend, as [`_shows_legend`](@ref) decides for the entries of every ranking there: for
the first, each dot by its marker, each limit it draws by its dotted mark and its dot's
marker, and its reference, where it draws one, by a dotted line named by its
`reference_label`; for a run compared against, its translucent dot and dashed line, named
by its `label`.
"""
function _add_to_key!(parts, plot::RankPlot, axis)
    rankings = [each for each in axis.scene.plots if each isa RankPlot]
    leader = first(rankings)
    own = _ranking_entries(leader)
    count = length(own.labels) + length(rankings) - 1
    _shows_legend(Makie.to_value(leader.legend), count) || return nothing
    if plot === leader
        append!(parts.elements, own.elements)
        append!(parts.labels, own.labels)
    else
        faint = _faint(_ranking_color(leader))
        push!(
            parts.elements,
            [
                Makie.LineElement(; color=faint, linestyle=_STYLE.compared_linestyle),
                Makie.MarkerElement(; marker=:circle, color=faint),
            ],
        )
        push!(parts.labels, Makie.to_value(plot.label))
    end
    return nothing
end

"""
    _ranking_entries(plot::RankPlot)
        -> @NamedTuple{elements::Vector{Any}, labels::Vector{String}}

Return the legend entries of a ranking drawn first in its axis: each dot by its marker, each
limit it draws by its dotted mark and its dot's marker, and its reference, where it draws
one, by a dotted line named by its `reference_label`.
"""
function _ranking_entries(plot)
    color = _ranking_color(plot)
    dots = Makie.to_value(plot.dots)
    elements, labels = Any[], String[]
    for dot in dots
        push!(
            elements,
            Makie.MarkerElement(;
                _dot_marks(
                    dot, dots, _dot_color(dot, color), _STYLE.rankplot.dot_strokewidth
                )...,
            ),
        )
        push!(labels, string(dot))
    end
    limits = Makie.to_value(plot.limits)
    if limits !== nothing
        for (column, dot) in enumerate(dots)
            any(isfinite, view(limits, :, column)) || continue
            push!(
                elements,
                [
                    Makie.LineElement(;
                        color=_STYLE.limit_color, linestyle=_STYLE.limit_linestyle
                    ),
                    Makie.MarkerElement(;
                        markersize=_STYLE.rankplot.limit_markersize,
                        _limit_marks(dot, dots)...,
                    ),
                ],
            )
            push!(labels, "$dot limit")
        end
    end
    if _draws_reference(plot)
        push!(elements, Makie.LineElement(; color, linestyle=_STYLE.reference_linestyle))
        push!(labels, Makie.to_value(plot.reference_label))
    end
    return (; elements, labels)
end
