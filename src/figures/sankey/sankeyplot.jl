# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# A Sankey diagram, how a total divides and where it goes, drawn by Makie from what
# `data/sankey/sankey_layout.jl` lays out.

"""
    sankeyplot(sources, targets, weights; quantity=nothing, order=:given,
               <keyword arguments>)
    sankeyplot(position::GridPosition, sources, targets, weights; <keyword arguments>)
    sankeyplot!(axis, sources, targets, weights; <keyword arguments>)

Draw a Sankey diagram: what flows from each source to each target, such as the power of each
voltage domain into each block and on to where its heat leaves. Each name is a bar as long
as what flows through it, and each link a ribbon as wide as its weight, from its source's
bar to its target's. `sankeyplot` returns the figure, the axis and the plot; given a
`position`, such as `figure[1, 2]`, it draws there and returns the axis and the plot;
`sankeyplot!` draws into an existing axis and returns the plot.

- `sources[k]` flows into `targets[k]` with `weights[k]`, one entry per link, in the
  figure's `units` of `quantity`, as [`Quantity`](@ref) says, `:plot`, the default, or
  `:engine`, such as W for [`POWER`](@ref) in either; left out by `sankeyplot!` in an axis
  that holds plots already, theirs; or plain numbers where `quantity` is `nothing`. The
  names and the hover write the weights in that unit. Names of any kind are compared as
  `string` writes them. A link whose weight is zero is not drawn.
- **The columns** follow the links: a name nothing flows into is in the first, and any other
  one column right of the furthest name flowing into it. A link that crosses a column
  without stopping goes through a gap kept for it there, never over a bar.
- **The order in a column** is the order the names first appear in, `order=:given`;
  `order=:fewer_crossings` moves the bars so that fewer ribbons cross, by the barycentre
  heuristic. A bar's ribbons leave it and reach it in the order of where they go and come
  from, top first.
- **A bar** is as long as what flows in and out of it. Where the two differ, it is two
  half-bars, the left as long as what flows in and the right as long as what flows out, and
  its name says both, with as many digits as tell them apart, `/MC  in 2.5 W, out 2 W`;
  otherwise its name says its total, `/L2  1.5 W`. A difference within rounding is no
  difference.
- **Colours**: the first column's bars take the group colours in turn, and their ribbons
  their colour; every later bar and ribbon is grey.

Hovering a ribbon names its link and weight; hovering a bar names it with what flows in and
out. `sankeyplot` widens its axis so that the names beside the first and the last column
fit, again when the figure is resized, where `sankeyplot!` leaves the axis to its owner.
`plot.names[]` holds the names, in the order of their numbers, and `plot.columns[]` each
one's column, from 0.

# Errors

- `DimensionMismatch` for `targets` or `weights` with not one per source.
- `ArgumentError` for a weight that is negative or not finite, for links that go round in
  a cycle, for an `order` other than `:given` or `:fewer_crossings`, for a `quantity` that
  is not a [`Quantity`](@ref) or does not add up, such as a temperature, and for `units`
  neither `:plot` nor `:engine`.

# Examples
```jldoctest
julia> using CalvanaPlots

julia> figure, axis, plot = sankeyplot(
           ["VDD", "VDD", "/CORE", "/CORE", "/L2"],
           ["/CORE", "/L2", "sink", "board", "sink"],
           [3.0, 1.0, 2.5, 0.5, 1.0];
           quantity=CalvanaPlots.POWER);

julia> plot.names[], plot.columns[]
(["VDD", "/CORE", "/L2", "sink", "board"], [0, 1, 1, 2, 2])
```
"""
Makie.@recipe SankeyPlot (sources, targets, weights) begin
    "The `Quantity` of the weights, or `nothing` for plain numbers."
    quantity = nothing
    "The units the weights are in and shown in: `:plot`, the quantity's unit, or `:engine`."
    units = :plot
    "The order of the bars in a column: `:given` or `:fewer_crossings`."
    order = :given
    "The size of the names written."
    name_fontsize = _STYLE.label_fontsize
end

"""
    Makie.plot!(plot::SankeyPlot)

Draw a [`sankeyplot`](@ref): each ribbon, then each bar, then each name.
"""
function Makie.plot!(plot::SankeyPlot)
    _check_sankey_quantity(Makie.to_value(plot.quantity))
    quantity = _in_units(Makie.to_value(plot.quantity), Makie.to_value(plot.units))
    style = _STYLE.sankeyplot
    layout = _sankey_layout(
        plot[1][], plot[2][], plot[3][]; order=Makie.to_value(plot.order), gaps=style.gaps
    )
    (; names, columns, inflow, outflow, tops, ribbons) = layout
    # The names are numbered first; a number past them is a pass, a gap kept in a column
    # for a link that crosses it, with no bar and no name.
    bars = eachindex(names)
    Makie.add_constant!(plot.attributes, :names, names)
    Makie.add_constant!(plot.attributes, :columns, columns[bars])

    # Written short beside a bar, and long where a reader hovers it.
    written(value) = _value_text(value, quantity, :short)
    hovered(value) = _value_text(value, quantity, :long)
    palette = _group_colors()
    # The place of each of the first column's bars, by name number: its group colour.
    place = Dict(name => k for (k, name) in enumerate(findall(iszero, columns)))
    # The colours, for now: the first column's bars in the group colours and their ribbons
    # in theirs, every later one grey, which loses the trace of a flow after one column.
    # Re-evaluate and improve: colouring each ribbon by the first column's bar it comes from
    # is faithful only by splitting a bar's out-flow in proportion to its in-flow, which
    # assumes the flows mix there.
    bar_color(name) =
        if haskey(place, name)
            _group_color(palette, place[name])
        else
            Makie.to_color(style.bar_color)
        end
    function ribbon_color(name)
        color = columns[name] == 0 ? bar_color(name) : Makie.to_color(style.ribbon_color)
        return Makie.RGBAf(color.r, color.g, color.b, style.ribbon_alpha)
    end
    half = style.bar_width / 2
    balanced(name) =
        inflow[name] == 0 || outflow[name] == 0 || _equivalent(inflow[name], outflow[name])
    # A ribbon meets a bar at its edge, and goes through a pass at the column's middle.
    edge(node) = node in bars ? half : 0.0

    steps = range(0, 1; length=_SANKEY_RIBBON_POINTS)
    # A smooth step, level where it leaves and where it arrives.
    rise = @. 3 * steps^2 - 2 * steps^3
    for ribbon in ribbons
        x0 = columns[ribbon.source] + edge(ribbon.source)
        x1 = columns[ribbon.target] - edge(ribbon.target)
        xs = @. x0 + (x1 - x0) * steps
        upper = @. ribbon.from + (ribbon.to - ribbon.from) * rise
        link = "$(names[ribbon.origin]) → $(names[ribbon.ending])"
        label = "$link: $(hovered(ribbon.weight))"
        Makie.band!(
            plot,
            Makie.Point2f.(xs, upper),
            Makie.Point2f.(xs, upper .- ribbon.weight);
            color=ribbon_color(ribbon.origin),
            inspector_label=(_, _, _) -> label,
        )
    end

    for name in bars
        x, top = columns[name], tops[name]
        rectangles = if balanced(name)
            extent = max(inflow[name], outflow[name])
            [Makie.Rect2f(x - half, top - extent, 2half, extent)]
        else
            [
                Makie.Rect2f(x - half, top - inflow[name], half, inflow[name]),
                Makie.Rect2f(x, top - outflow[name], half, outflow[name]),
            ]
        end
        Makie.poly!(
            plot,
            rectangles;
            color=bar_color(name),
            inspector_label=(_, _, _) -> join(
                (
                    names[name],
                    "in $(hovered(inflow[name]))",
                    "out $(hovered(outflow[name]))",
                ),
                '\n',
            ),
        )
    end

    last_column = maximum(columns[bars]; init=0)
    labels = map(bars) do name
        balanced(name) &&
            return "$(names[name])  $(written(max(inflow[name], outflow[name])))"
        # As many digits as tell the two apart, so that the name says what the half-bars
        # show: in 100 W, out 100.4 W, not both 100 W.
        written_in, written_out = _distinct_value_texts(
            inflow[name], outflow[name], quantity, :short
        )
        return "$(names[name])  in $written_in, out $written_out"
    end
    Makie.add_constant!(plot.attributes, :labels, labels)
    for right in (false, true)
        chosen = [name for name in bars if (columns[name] == last_column) == right]
        isempty(chosen) && continue
        Makie.text!(
            plot,
            [
                Makie.Point2f(
                    columns[name] + (right ? half : -half),
                    tops[name] - max(inflow[name], outflow[name]) / 2,
                ) for name in chosen
            ];
            text=labels[chosen],
            align=(right ? :left : :right, :center),
            offset=(right ? _SANKEY_NAME_OFFSET : -_SANKEY_NAME_OFFSET, 0),
            fontsize=plot.name_fontsize,
            glowcolor=style.name_halo_color,
            glowwidth=style.name_halo_width,
            inspectable=false,
        )
    end
    return plot
end

"""
    _SANKEY_NAME_OFFSET

How far a name is written from its bar, in pixels.
"""
const _SANKEY_NAME_OFFSET = 4

"""
    _SANKEY_RIBBON_POINTS

How many points each edge of a ribbon is drawn through.
"""
const _SANKEY_RIBBON_POINTS = 40

"""
    _check_sankey_quantity(quantity)

Throw `ArgumentError` for a `quantity` that is not a [`Quantity`](@ref), or that does not
add up, such as a temperature, whose values no bar can be the sum of.
"""
function _check_sankey_quantity(quantity)
    _check_quantity(quantity)
    quantity === nothing ||
        quantity.additive ||
        throw(
            ArgumentError(
                "quantity is $(quantity.name), which does not add up; a Sankey " *
                "diagram's bars are the sums of their ribbons, so its quantity must add " *
                "up, such as POWER",
            ),
        )
    return nothing
end

"""
    _make_room_for_sankey_names!(axis, plot::SankeyPlot)

Give `axis` the span across that holds every column and the names written left of the first
column and right of the last, again whenever the axis is laid out anew, as when the figure
is resized. A name's width is reckoned at the style's `glyph_width` of its size per
character.
"""
function _make_room_for_sankey_names!(axis, plot)
    columns, labels = plot.columns[], plot.labels[]
    isempty(columns) && return nothing
    last_column = maximum(columns)
    fontsize = Makie.to_value(plot.name_fontsize)
    width(label) = _STYLE.glyph_width * fontsize * length(label) + _SANKEY_NAME_OFFSET
    half = _STYLE.sankeyplot.bar_width / 2
    widest(column) = maximum(
        (width(labels[k]) for k in eachindex(columns) if columns[k] == column); init=0.0
    )
    left, right = widest(0), widest(last_column)
    function fit(area)
        pixels = area.widths[1]
        # The span holds the bars and, beside the first and the last, `left` and `right`
        # pixels of it: span = bars / (1 - (left + right) / pixels). Names as wide as the
        # axis, or wider, fit no span, and are left to its edges.
        share = (left + right) / pixels
        bars = last_column + 2half
        span = share < 1 ? bars / (1 - share) : bars
        low = -half - (share < 1 ? left / pixels * span : 0.0)
        Makie.xlims!(axis, low, low + span)
        return nothing
    end
    fit(axis.scene.viewport[])
    Makie.on(fit, axis.scene.viewport)
    return nothing
end

"""
    Makie.args_preferred_axis(::Type{<:SankeyPlot}, sources, targets, weights)

Let `sankeyplot(sources, targets, weights)` draw into a 2D `Axis`.
"""
Makie.args_preferred_axis(::Type{<:SankeyPlot}, sources, targets, weights) = Makie.Axis

function sankeyplot!(
    axis::Makie.Axis,
    sources::AbstractVector,
    targets::AbstractVector,
    weights::AbstractVector{<:Real};
    kwargs...,
)
    # Written as strings before Makie converts the arguments, which fails on a vector of
    # mixed kinds, such as symbols and numbers.
    args = (
        String[_link_name(name) for name in sources],
        String[_link_name(name) for name in targets],
        Float64.(weights),
    )
    attributes = Dict{Symbol,Any}(kwargs)
    attributes[:units] = _joined_units(axis, get(attributes, :units, nothing))
    return Makie.plot!(axis, SankeyPlot(args, attributes))
end

function sankeyplot(
    sources::AbstractVector,
    targets::AbstractVector,
    weights::AbstractVector{<:Real};
    figure=(;),
    kwargs...,
)
    return _figure_form(_sankeyplot_in!, figure, sources, targets, weights; kwargs...)
end

function sankeyplot(
    position::Makie.GridPosition,
    sources::AbstractVector,
    targets::AbstractVector,
    weights::AbstractVector{<:Real};
    kwargs...,
)
    return _position_form(_sankeyplot_in!, position, sources, targets, weights; kwargs...)
end

"""
    _sankeyplot_in!(position, sources, targets, weights; axis=(;), attributes...) -> Tuple

Draw a Sankey diagram at `position`: an axis with the attributes `axis`, with no ticks, grid
or frame, wide enough for the names beside the first and the last column. Return the axis
and the plot.
"""
function _sankeyplot_in!(position, sources, targets, weights; axis=(;), attributes...)
    ax = Makie.Axis(position; axis...)
    Makie.hidedecorations!(ax)
    Makie.hidespines!(ax)
    plot = sankeyplot!(ax, sources, targets, weights; attributes...)
    _make_room_for_sankey_names!(ax, plot)
    return ax, plot
end
