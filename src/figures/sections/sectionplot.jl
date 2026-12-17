# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The stack seen from the side, drawn by Makie from what `section_levels.jl` places and
# `section_columns.jl` computes.

"""
    sectionplot(layers::AbstractVector{LayerGeometry}; <keyword arguments>)
    sectionplot(chip::CompiledChip, catalog::CompiledCatalog; values, columns,
                <keyword arguments>)
    sectionplot(run::ChipRun, chip::CompiledChip; columns, moment=nothing, time=nothing,
                quantity=TEMPERATURE, units=:plot, <keyword arguments>)
    sectionplot(position::GridPosition, args...; <keyword arguments>)
    sectionplot!(axis, args...; <keyword arguments>)

Draw a chip's stack seen from the side, its lowest *Layer* at the bottom, and a value's
profile through it up each column asked for. `sectionplot` returns the figure, the axis and
the plot, with a legend of the columns to the right where there are no more than the
package's style allows a legend, ten, unless `legend` set to `true` or `false` decides;
given a `position`, such as
`figure[1, 2]`, it draws there and returns the axis and the plot; `sectionplot!` draws into
an existing axis and returns the plot, adding its profiles to the key of an axis a figure
made, and drawing none beside an axis of the caller's.

- **Each *Layer* is a band**, named with its thickness, in the unit that reads best for the
  stack, such as mm; from `layers`, what [`stack_geometry`](@ref) returns, in the
  documents' unit. `heights=:equal`, the default, draws every band as high as the next;
  `heights=:thickness` draws each as thick as it is. Two *Layers* side by side are drawn
  over one another, at one height.
- **Each *Interface* is a dashed line** on the face between the two *Layers* it joins, named
  with its thickness, and takes no height.
- **A *Layer* held at a fixed temperature is a line**, beyond the end of the stack it meets,
  named, with its value where a column gives one, as `AMBIENT, 45 °C held`.
- **A profile is a dot on each *Layer*'s band**, at its middle, the dots joined in order of
  height; a *Layer* with no value, or one that is not finite, has no dot, and the line
  breaks there. Beside the first
  profile's segments, `rises=true` writes the difference between their ends, a quarter of
  the way from the upper end, off the face between them: in K for a temperature in °C or K,
  in the unit shown otherwise.

`plot.band_names[]` and `plot.held_names[]` hold the names written on the bands and on the
held *Layers*' lines, lowest first, and `plot.section_limits[]` the span drawn, across and
up, which `sectionplot` gives its axis.

The figure works in `units`, as [`Quantity`](@ref) says: `:plot`, the default, a
temperature in °C, or `:engine`, in K; left out by `sectionplot!` in an axis that holds
plots already, theirs. Every value given of `quantity` is in that unit, and
the axis, the held *Layers*' values and the differences are written in it; a run's values
are converted into it.

From `layers`, `profiles` gives each profile's name paired with one value per *Layer*, and
`interfaces` each *Interface*'s `lower` and `upper`
*Layer*, by position, and `thickness`. From a `chip`, these are worked out: the
*Interfaces* from the chip, and the profiles from `values`, one per *Tile* or one per state,
as a steady state comes, up each of `columns`:

- `:average`, each *Layer*'s mean over all its *Tiles*;
- `:hottest`, the column above the *Tile* of largest value, off the *Layers* held at a
  fixed temperature;
- a *Tile*'s number, a path such as `"/GPU/SM0"`, or a domain, the column above the *Tiles*
  it names;
- a vector of these, one profile each.

A column's value on a *Layer* is the mean of the *Tiles* the column crosses, each weighted
by the area it shares with the column. From a `run`, `values` is its `quantity` at
`moment` or at `time`, as [`tilemap`](@ref) reads them: `:peak`, each *Tile*'s own largest
value over the run's *Steps*, so that a profile at `:peak` mixes times, as one at
`:trough` does; `:average`; `:last`; `:total_peak`, for a power or its density; a *Step*'s
number; or a `time` in s.

# Errors
- `ArgumentError` for `heights` not `:equal` or `:thickness`, a `quantity` that is not a
  [`Quantity`](@ref), `units` neither `:plot` nor `:engine`, `values` given without
  `columns` or `columns` without `values`, an empty `columns`, a column that names no *Tile*
  or that the chip does not hold, an *Interface* joining a *Layer* the stack does not have,
  `interfaces` given with a `chip`, which gives its own, and, from a run, what
  [`tilemap`](@ref) refuses of a `chip`, a `quantity`, a `moment` and a `time`.
- `DimensionMismatch` for a profile with not one value per *Layer*, and for `values` with
  not one per *Tile* nor one per state.

# Examples
```jldoctest
julia> using CalvanaPlots; using CalvanaPlots: stack_geometry

julia> using CalvanaEngine.Geometry: AARect, AARegion

julia> stack = stack_geometry(
           [AARegion(AARect(0, 0, 1, 1)), AARegion(AARect(0, 0, 1, 1)),
            AARegion(AARect(0, 0, 1, 1))],
           [1, 2, 3],
           [(name=:DIE, bottom=0.0, thickness=0.1, fixed=false),
            (name=:SINK, bottom=0.1, thickness=5.0, fixed=false),
            (name=:AMBIENT, bottom=5.1, thickness=1.0, fixed=true)],
       );

julia> figure, axis, plot = sectionplot(stack;
           profiles=["centre" => [85.0, 55.0, 45.0]],  # in °C
           interfaces=[(lower=1, upper=2, thickness=0.02)],
           quantity=CalvanaPlots.TEMPERATURE);

julia> plot.band_names[]  # the documents' unit, from `layers`
2-element Vector{String}:
 "DIE, 0.1"
 "SINK, 5"

julia> plot.held_names[]  # the air's value, in °C
1-element Vector{String}:
 "AMBIENT, 45 °C held"
```
"""
Makie.@recipe SectionPlot (layers,) begin
    "Each profile's name paired with one value per *Layer*, in the figure's units."
    profiles = Pair{String,Vector{Float64}}[]
    "Each *Interface*'s `lower` and `upper` *Layer*, by position, and `thickness`."
    interfaces = @NamedTuple{lower::Int, upper::Int, thickness::Float64}[]
    "The `Quantity` the values are, such as `TEMPERATURE`, or `nothing` for plain numbers."
    quantity = nothing
    "The units the values are in and shown in: `:plot`, the quantity's unit, or `:engine`."
    units = :plot
    "`:equal` to draw the bands equally high, `:thickness` to draw each as thick as it is."
    heights = :equal
    "Whether the differences along the first profile are written beside it."
    rises = true
    "The metres in one unit of the documents' lengths, or `nothing` to write that unit."
    metres_per_unit = nothing
    "The colours the bands take in turn, from the lowest."
    band_colors = _STYLE.sectionplot.band_colors
    "The colour of an *Interface*'s line and name."
    interface_color = _STYLE.sectionplot.interface_color
    "The colour of a held *Layer*'s line and name."
    held_color = _STYLE.sectionplot.held_color
    "The width of a held *Layer*'s line."
    held_width = _STYLE.sectionplot.held_width
    "The size of the names and the differences written."
    name_fontsize = _STYLE.label_fontsize
    "Whether the legend of the profiles is shown; left out, where they are few enough."
    legend = nothing
end

"""
    Makie.plot!(plot::SectionPlot)

Draw a [`sectionplot`](@ref): the bands, the *Interfaces*' and the held *Layers*' lines,
their names, and each profile.
"""
function Makie.plot!(plot::SectionPlot)
    stack = plot[1][]
    _check_quantity(Makie.to_value(plot.quantity))
    quantity = _in_units(Makie.to_value(plot.quantity), Makie.to_value(plot.units))
    levels = _section_levels(stack, Makie.to_value(plot.heights))
    profiles = map(Makie.to_value(plot.profiles)) do (name, values)
        length(values) == length(stack) || throw(
            DimensionMismatch(
                "the profile $(repr(name)) has $(length(values)) values for a stack of " *
                "$(length(stack)) Layers; expected one per Layer, NaN for none",
            ),
        )
        # A value that is not finite is no value: no dot, and a break in the line.
        return name => Float64[isfinite(value) ? value : NaN for value in values]
    end
    interfaces = Makie.to_value(plot.interfaces)
    for (; lower, upper) in interfaces
        (checkbounds(Bool, stack, lower) && checkbounds(Bool, stack, upper)) || throw(
            ArgumentError(
                "an Interface joins Layers $lower and $upper, but the stack has " *
                "$(length(stack)) Layers; expected positions in 1:$(length(stack))",
            ),
        )
    end
    left, right = _section_xrange(profiles)
    Makie.add_constant!(
        plot.attributes, :section_limits, ((left, right), (levels.low, levels.high))
    )
    thickness = _thickness_text(stack, interfaces, Makie.to_value(plot.metres_per_unit))

    solid = findall(geometry -> !geometry.fixed, stack)
    colors = Makie.to_value(plot.band_colors)
    Makie.hspan!(
        plot,
        [levels.bands[k].bottom for k in solid],
        [levels.bands[k].top for k in solid];
        color=[Makie.to_color(colors[mod1(n, length(colors))]) for n in eachindex(solid)],
        inspectable=false,
    )
    Makie.add_constant!(
        plot.attributes,
        :band_names,
        ["$(stack[k].name), $(thickness.layers[k])" for k in solid],
    )
    Makie.text!(
        plot,
        [
            Makie.Point2f(right, (levels.bands[k].bottom + levels.bands[k].top) / 2) for
            k in solid
        ];
        text=plot.band_names,
        align=(:right, :center),
        offset=(-4, 0),
        fontsize=plot.name_fontsize,
        inspectable=false,
    )

    heights = _interface_heights(interfaces, levels)
    shown = findall(!isnan, heights)
    # Makie's `hlines` cannot give the axis its limits with no line, so none is made then.
    isempty(shown) || Makie.hlines!(
        plot,
        heights[shown];
        color=plot.interface_color,
        linestyle=:dash,
        inspectable=false,
    )
    Makie.text!(
        plot,
        [Makie.Point2f(right, heights[k]) for k in shown];
        text=["interface, $(thickness.interfaces[k])" for k in shown],
        align=(:right, :bottom),
        offset=(-4, 2),
        fontsize=plot.name_fontsize,
        color=plot.interface_color,
        inspectable=false,
    )

    held = findall(!isnan, levels.held)
    Makie.add_constant!(
        plot.attributes,
        :held_names,
        [_held_name(stack[k], k, profiles, quantity) for k in held],
    )
    isempty(held) || Makie.hlines!(
        plot,
        levels.held[held];
        color=plot.held_color,
        linewidth=plot.held_width,
        inspectable=false,
    )
    # A line above the stack is named below it, one below above it, so that every name
    # stays inside the span the axis is given.
    lowest = minimum(k -> levels.bands[k].bottom, solid; init=0.0)
    above = [levels.held[k] > lowest for k in held]
    Makie.text!(
        plot,
        [Makie.Point2f(left, levels.held[k]) for k in held];
        text=plot.held_names,
        align=[(:left, up ? :top : :bottom) for up in above],
        offset=[(4, up ? -3 : 3) for up in above],
        fontsize=plot.name_fontsize,
        color=plot.held_color,
        inspectable=false,
    )

    _plot_profiles!(plot, stack, levels, profiles, quantity)
    return plot
end

"""
    _plot_profiles!(plot::SectionPlot, stack, levels, profiles, quantity)

Draw each of `profiles` as dots on the bands `levels` places, joined in order of height,
each in a group colour in turn; and, where `rises` is set, the differences along the first.
"""
function _plot_profiles!(plot, stack, levels, profiles, quantity)
    palette = _group_colors()
    order = sortperm([(band.bottom + band.top) / 2 for band in levels.bands])
    difference = _difference_quantity(quantity)
    for (n, (_, values)) in enumerate(profiles)
        points = [
            Makie.Point2f(values[k], (levels.bands[k].bottom + levels.bands[k].top) / 2) for
            k in order if !stack[k].fixed
        ]
        color = _group_color(palette, n)
        Makie.scatterlines!(
            plot,
            points;
            color,
            linewidth=_STYLE.line_width,
            markersize=_STYLE.markersize,
            inspectable=false,
        )
        n == 1 && Makie.to_value(plot.rises) || continue
        places, texts = Makie.Point2f[], String[]
        for (a, b) in zip(points[1:(end - 1)], points[2:end])
            (isfinite(a[1]) && isfinite(b[1])) || continue
            push!(places, a + 0.75f0 * (b - a))
            push!(texts, _value_text(abs(b[1] - a[1]), difference, :short))
        end
        Makie.text!(
            plot,
            places;
            text=texts,
            align=(:left, :center),
            offset=(6, 0),
            fontsize=plot.name_fontsize,
            color,
            inspectable=false,
        )
    end
    return nothing
end

"""
    _held_name(geometry::LayerGeometry, k::Integer, profiles, quantity) -> String

Return the name a held *Layer*, the `k`-th of the stack, is written with: its name, its
value from the first of `profiles` that gives it one, in the unit of `quantity`, and
`held`.
"""
function _held_name(geometry::LayerGeometry, k::Integer, profiles, quantity)
    index = findfirst(((_, values),) -> isfinite(values[k]), profiles)
    index === nothing && return "$(geometry.name), held"
    value = _value_text(last(profiles[index])[k], quantity, :short)
    return "$(geometry.name), $value held"
end

"""
    _thickness_text(stack, interfaces, metres_per_unit)
        -> @NamedTuple{layers::Vector{String}, interfaces::Vector{String}}

Return each *Layer*'s and each *Interface*'s thickness as written, a length, as
[`_value_text`](@ref) writes one: in metres, with the SI prefix that reads best for each
thickness, where `metres_per_unit` is known, and as a number in the documents' unit
otherwise.
"""
function _thickness_text(stack, interfaces, metres_per_unit)
    quantity = _length_quantity(metres_per_unit)
    (; factor) = _from_engine(quantity.name, quantity.unit; metres_per_unit)
    written(t) = _value_text(factor * t, quantity)
    return (;
        layers=[written(geometry.thickness) for geometry in stack],
        interfaces=[written(film.thickness) for film in interfaces],
    )
end

"""
    Makie.args_preferred_axis(::Type{<:SectionPlot}, layers)

Let `sectionplot(layers)` draw into a 2D `Axis`.
"""
Makie.args_preferred_axis(::Type{<:SectionPlot}, layers) = Makie.Axis

function sectionplot(layers::AbstractVector{LayerGeometry}; figure=(;), kwargs...)
    return _figure_form(_sectionplot_in!, figure, layers; kwargs...)
end

function sectionplot(chip::CompiledChip, catalog::CompiledCatalog; figure=(;), kwargs...)
    return _figure_form(_sectionplot_in!, figure, chip, catalog; kwargs...)
end

function sectionplot(run::ChipRun, chip::CompiledChip; figure=(;), kwargs...)
    return _figure_form(_sectionplot_in!, figure, run, chip; kwargs...)
end

function sectionplot(position::Makie.GridPosition, args...; kwargs...)
    return _position_form(_sectionplot_in!, position, args...; kwargs...)
end

function sectionplot!(axis::Makie.Axis, layers::AbstractVector{LayerGeometry}; kwargs...)
    _check_legend(get(kwargs, :legend, nothing))
    attributes = Dict{Symbol,Any}(kwargs)
    attributes[:units] = _joined_units(axis, get(attributes, :units, nothing))
    plot = Makie.plot!(axis, SectionPlot((layers,), attributes))
    _keyed(axis) && _refresh_key!(axis)
    return plot
end

function sectionplot!(axis, chip::CompiledChip, catalog::CompiledCatalog; kwargs...)
    (layers, attributes) = _section_arguments(chip, catalog; kwargs...)
    return sectionplot!(axis, layers; attributes...)
end

function sectionplot!(axis, run::ChipRun, chip::CompiledChip; units=nothing, kwargs...)
    units = _joined_units(axis, units)
    (layers, attributes) = _section_arguments(run, chip; units, kwargs...)
    return sectionplot!(axis, layers; attributes...)
end

"""
    _section_arguments(args...; kwargs...) -> Tuple

Return what a section is drawn with, from what a caller gives: the *Layers* and the
attributes. From a `chip`, the attributes gain its unit of length, its *Interfaces* and,
from `values` and `columns`, the profiles; from a `run`, the values are its `quantity` at
`moment` or `time`.
"""
function _section_arguments(layers::AbstractVector{LayerGeometry}; kwargs...)
    return (layers, (; kwargs...))
end
function _section_arguments(
    chip::CompiledChip, catalog::CompiledCatalog; values=nothing, columns=nothing, kwargs...
)
    (values === nothing) == (columns === nothing) || throw(
        ArgumentError(
            "give `values` and `columns` together: the values are drawn up the columns, " *
            "and a column needs values",
        ),
    )
    haskey(kwargs, :interfaces) && throw(
        ArgumentError(
            "a chip gives its own Interfaces; leave out `interfaces`, or draw " *
            "`stack_geometry(chip, catalog)` with them",
        ),
    )
    stack = stack_geometry(chip, catalog)
    attributes = Dict{Symbol,Any}(kwargs)
    attributes[:metres_per_unit] = metres_per_unit(chip)
    attributes[:interfaces] = _chip_interfaces(chip)
    if values !== nothing
        per_tile = _tile_values(values, _tile_counts(stack))
        attributes[:profiles] = _section_profiles(stack, per_tile, columns, catalog)
    end
    return (stack, (; attributes...))
end
function _section_arguments(
    run::ChipRun,
    chip::CompiledChip;
    columns,
    moment=nothing,
    time=nothing,
    quantity::Quantity=TEMPERATURE,
    units=nothing,
    kwargs...,
)
    # Left out, the units of a new axis, which a section drawn from a run makes.
    units = something(units, :plot)
    moment = _resolve_moment(moment, time, Simulation.times(run))
    values = _to_shown_unit!(
        _map_values(run, chip, quantity, moment), _in_units(quantity, units)
    )
    return _section_arguments(
        chip, run.catalog; values, columns, quantity, units, kwargs...
    )
end

"""
    _sectionplot_in!(position, args...; axis=(;), kwargs...) -> Tuple

Draw a section at `position` of what `args` and `kwargs` give, as
[`_section_arguments`](@ref) reads them: an axis with the attributes `axis`, labelled by the
quantity across and with no scale up, spanning the section drawn, and the legend of the
profiles as its key where it is shown. Return the axis and the plot.
"""
function _sectionplot_in!(position, args...; axis=(;), kwargs...)
    (layers, attributes) = _section_arguments(args...; kwargs...)
    # Checked here as well as in the recipe: the axis label reads the quantity first.
    _check_quantity(get(attributes, :quantity, nothing))
    units = something(get(attributes, :units, nothing), :plot)
    quantity = _in_units(get(attributes, :quantity, nothing), units)
    profiles = get(attributes, :profiles, Pair{String,Vector{Float64}}[])
    ax = Makie.Axis(
        position;
        xlabel=_axis_label(quantity),
        xgridvisible=false,
        ygridvisible=false,
        yticksvisible=false,
        yticklabelsvisible=false,
        xticksvisible=(!isempty(profiles)),
        xticklabelsvisible=(!isempty(profiles)),
        axis...,
    )
    plot = sectionplot!(ax, layers; attributes...)
    Makie.limits!(ax, plot.section_limits[]...)
    _refresh_key!(ax)
    return ax, plot
end

"""
    _add_to_key!(parts, plot::SectionPlot, axis)

Add to the key of `axis` the profiles of `plot`, each by its line and dot, where it has
profiles and its `legend` asks for them, as [`_shows_legend`](@ref) decides.
"""
function _add_to_key!(parts, plot::SectionPlot, axis)
    profiles = Makie.to_value(plot.profiles)
    _check_legend(Makie.to_value(plot.legend))
    (isempty(profiles) || !_shows_legend(Makie.to_value(plot.legend), length(profiles))) &&
        return nothing
    palette = _group_colors()
    for (n, (name, _)) in enumerate(profiles)
        color = _group_color(palette, n)
        push!(
            parts.elements,
            [
                Makie.LineElement(; color, linewidth=_STYLE.legend_line_width),
                Makie.MarkerElement(; color, marker=:circle, markersize=_STYLE.markersize),
            ],
        )
        push!(parts.labels, name)
    end
    return nothing
end
