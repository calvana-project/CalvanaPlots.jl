# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# Each group's values over time as one line, drawn with `timeplot`, and the band of its
# spread behind it.

"""
    groupplot(times, values; groups=nothing, names=nothing, quantity=nothing,
              reduction=nothing, band=nothing, <keyword arguments>)
    groupplot(run::ChipRun[, selection]; quantity=TEMPERATURE, reduction=nothing,
              band=nothing, <keyword arguments>)
    groupplot!(axis, args...; <keyword arguments>)

Draw each group's values over time as one line, its series or its *Tiles* reduced to one
value at each time, and a band behind it from the group's lowest value to its highest.
`groupplot` returns the figure, the axis and the plot; `groupplot!` draws into an existing
axis and returns the plot. The lines are a [`timeplot`](@ref), so its axes, units, legend,
downsampling and further calls into one axis hold here too.

- From plain numbers, `values` holds one series a row, one column per time in `times`,
  in s, and `groups` one group number per series, from 1; left out, each series is a group.
- From a `run`, the groups are the *Tiles* each item of `selection` names, as `timeplot`
  takes it: a *Tile*'s number, a path such as `"/GPU"`, a domain, or a vector of them. Left
  out, they are the *Nodes* of the first level of the *Leaf* paths that parts the chip,
  `GPU`, `CPU` and `NPU` where every *Tile* is under `/SoC`. The `quantity` is
  [`TEMPERATURE`](@ref), drawn from the run's start, or [`POWER`](@ref), drawn at the end of
  each *Step*.

# Reduction and band

`reduction` is any function from a group's values at one time to one value: `maximum`,
`minimum`, `sum`, `Statistics.mean`, `v -> quantile(v, 0.9)`. Left out, it follows the
quantity: the sum of an additive quantity, such as power; the worst otherwise, the hottest
*Tile* of a temperature, the least margin of a margin; and the mean of plain numbers.

`band` draws, behind each line, the group's lowest and highest value at each time, in the
group's colour; left out, it is drawn unless the quantity is additive and no `reduction` is
given, since around a sum the *Tiles*' own values would sit far below the line.

# Errors

The errors of [`timeplot`](@ref), and `ArgumentError` for a run's `quantity` that is neither
a temperature nor a power, and for a *Tile* number the chip does not hold.

# Examples
```jldoctest
julia> using CalvanaPlots

julia> values = [300.0 320.0 310.0; 340.0 350.0 330.0];  # two Tiles of one group, in K

julia> figure, axis, plot = groupplot(
           [0.001, 0.002, 0.003], values; groups=[1, 1], quantity=CalvanaPlots.TEMPERATURE
       );

julia> round.(plot.values[]; digits=2)  # the hottest Tile at each time, in K
1×3 Matrix{Float64}:
 340.0  350.0  330.0
```
"""
function groupplot(
    times::AbstractVector{<:Real},
    values::AbstractMatrix{<:Real};
    figure=(;),
    axis=(;),
    kwargs...,
)
    return _groupplot_figure(figure, axis, times, values; kwargs...)
end

function groupplot(run::ChipRun, selection=nothing; figure=(;), axis=(;), kwargs...)
    return _groupplot_figure(figure, axis, run, selection; kwargs...)
end

function groupplot!(
    axis,
    times::AbstractVector{<:Real},
    values::AbstractMatrix{<:Real};
    groups=nothing,
    names=nothing,
    quantity=nothing,
    reduction=nothing,
    band=nothing,
    kwargs...,
)
    _check_quantity(quantity)
    members = _series_members(groups, size(values, 1))
    (; reduction, band) = _group_reduction(quantity, reduction, band)
    series = _reduced_series(
        step -> view(values, :, step), size(values, 2), members, reduction, band
    )
    return _draw_groups!(axis, times, series, names, quantity; kwargs...)
end

function groupplot!(
    axis,
    run::ChipRun,
    selection=nothing;
    quantity::Quantity=TEMPERATURE,
    reduction=nothing,
    band=nothing,
    kwargs...,
)
    (; members, names) = _run_groups(run, selection)
    (; reduction, band) = _group_reduction(quantity, reduction, band)
    series = _run_group_series(run, members, quantity, reduction, band)
    return _draw_groups!(axis, series.times, series, names, quantity; kwargs...)
end

"""
    _group_reduction(quantity, reduction, band) -> @NamedTuple{reduction, band::Bool}

Return the reduction and whether a band is drawn, the ones given, or, left out, the
quantity's default reduction, and a band unless the quantity is additive and no reduction is
given.
"""
function _group_reduction(quantity, reduction, band)
    given = reduction !== nothing
    additive = quantity !== nothing && quantity.additive
    return (;
        reduction=something(reduction, _default_reduction(quantity)),
        band=something(band, !(additive && !given)),
    )
end

"""
    _groupplot_figure(figure, axis, args...; kwargs...) -> Makie.FigureAxisPlot

Make a figure with the attributes `figure`, an axis in its first cell with the attributes
`axis`, as [`timeplot`](@ref) makes them, and draw `groupplot!` there.
"""
function _groupplot_figure(figure, axis, args...; kwargs...)
    fig = Makie.Figure(; figure...)
    ax = _timeplot_axis(fig[1, 1], axis)
    return Makie.FigureAxisPlot(fig, ax, groupplot!(ax, args...; kwargs...))
end

"""
    _draw_groups!(axis, times, series, names, quantity; kwargs...) -> TimePlot

Draw each group's reduced values in `series` as a line, with [`timeplot!`](@ref), named by
`names`, and, where `series` holds the lowest and highest values, each group's band behind
its line, in the line's colour and the style's opacity. Return the lines' plot.
"""
function _draw_groups!(axis, times, series, names, quantity; kwargs...)
    plot = timeplot!(axis, times, series.values; names, quantity, kwargs...)
    series.low === nothing && return plot
    factor = Makie.to_value(plot.shown_time_unit).factor
    colors = Makie.to_value(plot.colors)
    scene = Makie.parent_scene(plot)
    for group in axes(series.values, 1)
        low = _to_shown_unit!(series.low[group, :], quantity)
        high = _to_shown_unit!(series.high[group, :], quantity)
        kept = sort!(
            union(
                _m4_indices(times, low, _STYLE.columns),
                _m4_indices(times, high, _STYLE.columns),
            ),
        )
        color = Makie.RGBAf(Makie.RGBf(_group_color(colors, group, 1)), _STYLE.band_alpha)
        band = Makie.band!(
            scene, times[kept] ./ factor, low[kept], high[kept]; color, inspectable=false
        )
        Makie.translate!(band, 0, 0, -1)  # behind the lines
    end
    return plot
end
