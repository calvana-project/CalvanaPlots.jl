# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# How figures colour by value in Makie's terms, shared across subjects: a Tile's colour, for
# the map and the 3D view, by value through a colormap and a range, by category in the
# group colours, or in one colour, registered in a plot's compute graph, with what hovering
# a Tile says of it, and what the key shows of it; and one colour range over several plots,
# linked through attributes each plot keeps, with no figure named.

"""
    _KIND_NAMES

What each kind of [`_color_kind`](@ref) is called in a message.
"""
const _KIND_NAMES = (;
    values="a vector of values", categories="a vector of categories", one="one colour"
)

"""
    _color_tiles!(plot, counts, drawn::Symbol)

Register in the compute graph of `plot`, a map or a 3D view, how its *Tiles* are coloured,
from its attributes `color`, `quantity`, `units`, `colorrange`, `relative`, `colormap`,
`categories`, `nan_color` and `linked_span`; `counts` is what [`_tile_counts`](@ref)
returns, and `drawn` names the attribute holding the *Tiles* drawn, whose values the colour
range spans. The outputs:

- `tile_values`, one value per *Tile* where `color` is a vector of numbers, `nothing`
  otherwise;
- `value_span`, the span of the finite values of the *Tiles* drawn, as
  [`_value_span`](@ref) gives it;
- `tile_colorrange`, the range values are coloured over, in the plot's units, as
  [`_color_range`](@ref) gives it over `linked_span`, where [`linkcolors!`](@ref) sets
  one, and otherwise over `value_span`; `(0, 1)` with no values;
- `tile_colormap`, `colormap`, or the one the style gives the quantity;
- `tile_colors`, each *Tile*'s colour: its value; or, for categories, its category's group
  colour in the order [`_category_order`](@ref) gives, and `nan_color` for a *Tile* in
  none; or the one colour given.

It gives `plot` its link group too, as [`_keep_link_group!`](@ref) does, with the kind of
its `color`.

`color` keeps the kind it had when the plot was made: a later `color` of another kind
throws `ArgumentError` naming both, where the graph resolves it.
"""
function _color_tiles!(plot, counts, drawn::Symbol)
    kind = _color_kind(Makie.to_value(plot.color))
    map!(plot.attributes, [:color], :tile_values) do color
        now = _color_kind(color)
        now === kind || throw(
            ArgumentError(
                "`color` was $(_KIND_NAMES[kind]) when the plot was made and cannot " *
                "become $(_KIND_NAMES[now]); make a new plot",
            ),
        )
        kind === :values || return nothing
        return _tile_values(color, counts)
    end
    map!(plot.attributes, [:tile_values, drawn], :value_span) do values, tiles
        values === nothing && return (; low=Inf, high=(-Inf))
        return _value_span(view(values, tiles))
    end
    # The quantity is read here, not kept as an output of its own: an output takes the type
    # of its first value, and a quantity set later on a plot made with none would not fit.
    map!(
        plot.attributes,
        [
            :tile_values,
            :value_span,
            :linked_span,
            :colorrange,
            :quantity,
            :units,
            :relative,
        ],
        :tile_colorrange,
    ) do values, own, linked, given, quantity, units, relative
        _check_quantity(quantity)
        shown = _in_units(quantity, units)
        values === nothing && return (0.0, 1.0)
        given = given isa Makie.Automatic ? nothing : given
        return _color_range(_span(own, linked), given, shown, relative)
    end
    map!(plot.attributes, [:colormap, :quantity], :tile_colormap) do colormap, quantity
        return something(colormap, _look(quantity).colormap)
    end
    map!(
        plot.attributes, [:color, :tile_values, :categories, :nan_color], :tile_colors
    ) do color, values, order, nan_color
        kind === :values && return values
        kind === :one && return Makie.to_color(color)
        _check_categories(color, counts)
        (; indices) = _category_order(color, order)
        palette = _group_colors()
        none = Makie.to_color(nan_color)
        return [k == 0 ? none : _group_color(palette, k) for k in indices]
    end
    _keep_link_group!(plot, kind)
    return nothing
end

"""
    _tile_hover(plot, geometry::LayerGeometry, rect::Integer) -> String

Return what hovering the `rect`-th rectangle of `geometry` shows in `plot`, a map or a 3D
view: its *Tile*, its *Layer*, its *Leaf*, and its value, as [`_tile_label`](@ref) writes
it, or its category, `none` for a *Tile* in none.
"""
function _tile_hover(plot, geometry::LayerGeometry, rect::Integer)
    color = Makie.to_value(plot.color)
    _color_kind(color) === :categories || return _tile_label(
        geometry, rect, Makie.to_value(plot.tile_values), _shown_quantity(plot)
    )
    category = color[geometry.tiles[rect]]
    name = category === nothing ? "none" : _category_name(category)
    return _tile_label(geometry, rect, nothing, nothing) * "\ncategory " * name
end

"""
    _add_tile_colors!(parts, plot)

Add to `parts`, as [`_add_to_key!`](@ref) takes them, what reads the colours of `plot`, a
map or a 3D view: a colour bar labelled by its quantity, in its units, for values, where
`parts` holds none yet; its categories, each by a patch of its colour, in the order they
take colours, where its `legend` asks for them, as [`_shows_legend`](@ref) decides; and
nothing for one colour.
"""
function _add_tile_colors!(parts, plot)
    color = Makie.to_value(plot.color)
    kind = _color_kind(color)
    if kind === :values
        label = _axis_label(_shown_quantity(plot))
        parts.colorbar[] === nothing && (parts.colorbar[] = (; plot, label))
    elseif kind === :categories
        (; names) = _category_order(color, Makie.to_value(plot.categories))
        _shows_legend(Makie.to_value(plot.legend), length(names)) || return nothing
        palette = _group_colors()
        for (k, name) in enumerate(names)
            push!(parts.elements, Makie.PolyElement(; color=_group_color(palette, k)))
            push!(parts.labels, name)
        end
    end
    return nothing
end

"""
    _LINKED_ATTRIBUTES

The attributes a plot keeps for [`linkcolors!`](@ref) to link its colours: `link_group`,
its link group, as [`_keep_link_group!`](@ref) gives it; `value_span`, the span of the
values it colours, an output; `linked_span`, the span it colours over once linked, which it
takes; and `quantity` and `units`, what its values are.
"""
const _LINKED_ATTRIBUTES = (:link_group, :value_span, :linked_span, :quantity, :units)

"""
    _LinkCell

The changeable cell a plot keeps its link group in, as its constant attribute
`link_group`: `group`, the plots it is linked with, each held weakly; `kind`, how the plot
colours, as [`_color_kind`](@ref) names it, which only `:values` lets it be linked; and
`listened`, whether [`linkcolors!`](@ref) listens to the plot already.
"""
mutable struct _LinkCell
    # Weakly, so that a plot deleted from its figure leaves no reference behind in the
    # plots linked with it, each of which holds the group.
    "The plots linked together, this one included, each held weakly."
    group::Vector{WeakRef}
    "How the plot colours, `:values`, `:categories` or `:one`, fixed when it is made."
    const kind::Symbol
    "Whether the plot's `value_span` is listened to, which it is once linked."
    listened::Bool
end

"""
    _keep_link_group!(plot, kind::Symbol)

Give `plot` what [`linkcolors!`](@ref) links it by, from when it is made: a constant
attribute `link_group`, a [`_LinkCell`](@ref) holding its link group, the plots it is
linked with, at first itself alone, and `kind`, how it colours, as [`_color_kind`](@ref)
names it.

Throws `AssertionError` for a `plot` that lacks one of the other attributes of
[`_LINKED_ATTRIBUTES`](@ref), which `linkcolors!` reads and sets.
"""
function _keep_link_group!(plot, kind::Symbol)
    lacking = [
        name for name in _LINKED_ATTRIBUTES if name !== :link_group && !haskey(plot, name)
    ]
    isempty(lacking) || throw(
        AssertionError(
            "a plot keeping a link group keeps " *
            join(filter(!=(:link_group), _LINKED_ATTRIBUTES), ", ", " and ") *
            "; this $(Makie.plotfunc(plot)) keeps no " *
            join(lacking, ", ", " or "),
        ),
    )
    cell = _LinkCell([WeakRef(plot)], kind, false)
    Makie.add_constant!(plot.attributes, :link_group, cell)
    return nothing
end

"""
    _listen_for_link!(plot)

Listen to `plot`'s `value_span`, once whatever the number of calls: when its values change,
the listener works out again the range of the link group the plot's cell holds then.
"""
function _listen_for_link!(plot)
    cell = _link_cell(plot)
    cell.listened && return nothing
    # Listened only once linked: a listener makes the plot's colours resolve at every
    # change, where an unlinked plot resolves them when they are read.
    # The listener reads the group through the cell when it fires, not the group of now,
    # so that a group merged later is the one it finds, and no listener is replaced.
    listener = Makie.on(_ -> _relink!(cell.group), plot.attributes[:value_span])
    push!(plot.deregister_callbacks, listener)
    cell.listened = true
    return nothing
end

"""
    _Linkable

What [`linkcolors!`](@ref) takes: a plot, or what a figure returns, a figure with its
axis and plot or an axis with its plot.
"""
const _Linkable = Union{Makie.AbstractPlot,Makie.FigureAxisPlot,Makie.AxisPlot}

"""
    linkcolors!(plot, plots...)

Link the colour ranges of `plot` and `plots`, as Makie's `linkaxes!` links axes: each then
spans the values of them all, and keeps doing so as any of them changes, so that one colour
is one value in every plot and their colour bars agree. Use it for maps compared side by
side, or a dashboard's views of one quantity. Each is a plot, or what a figure returns,
whose plot is linked.

It links the figures of this package that colour by values through a colour range: the
plots of [`tilemap`](@ref), [`stackplot3d`](@ref) and [`laneplot`](@ref), each of which
keeps a link group, the plots it is linked with, from when it is made.

- **Linking is transitive**: a plot linked with `b` and then `b` with `c` gives the three
  one range, and linking a plot of one group with a plot of another joins both groups.
- The range spanned is each plot's own rule, over the values of them all: symmetric about
  zero for a margin or a difference, and the style's fixed range, unchanged, for a
  quantity that has one, such as a temperature, unless `relative` is set.
- A plot given a `colorrange` keeps it; its values still count in the others' range.
- **A plot that colours by no values is left unlinked, with a warning**: a plot coloured by
  categories or in one colour, and lanes with no value behind them, have no range to share.
  The others are linked.
- A plot deleted from its figure adds no values, and the others no longer change it.
  Plots all deleted are linked to no effect.

Throws `ArgumentError` for a plot that keeps no link group, such as Makie's own `heatmap`,
naming its function, and for plots whose values are not of one quantity in one system of
units, as each is when linked, the plots already linked with them included. A call that
throws links nothing, and warns of nothing.

# Examples
```jldoctest
julia> using CalvanaPlots; using CalvanaPlots: stack_geometry, POWER

julia> using CalvanaEngine.Geometry: AARect, AARegion

julia> stack = stack_geometry(
           [AARegion(AARect(0, 0, 1, 1)), AARegion(AARect(1, 0, 2, 1))],
           [1, 1],
           [(name=:DIE, bottom=0.0, thickness=0.1, fixed=false)],
       );

julia> before = tilemap(stack, :DIE; color=[1.0, 2.0], quantity=POWER).plot;

julia> after = tilemap(stack, :DIE; color=[3.0, 6.0], quantity=POWER).plot;

julia> linkcolors!(before, after)

julia> before.tile_colorrange[], after.tile_colorrange[]  # one range, 1 to 6 W
((1.0, 6.0), (1.0, 6.0))
```
"""
function linkcolors!(plot::_Linkable, plots::_Linkable...)
    given = map(_linked_plot, (plot, plots...))
    foreach(_check_linkable, given)
    by_values = filter(_colours_by_values, given)
    group = _merged_group(by_values)
    members = _drawn_members(group)
    shown = [_shown_quantity(each) for each in members]
    # `allequal` is true of no plots at all: plots all deleted from their figures are
    # linked to no effect, not refused.
    allequal(shown) || throw(
        ArgumentError(
            "linked plots show one quantity in one system of units; these show " *
            join(unique(_quantity_name.(shown)), ", ", " and "),
        ),
    )
    for each in Iterators.filter(!_colours_by_values, given)
        _warn_unlinked(each, !isempty(by_values))
    end
    for each in members
        _link_cell(each).group = group
        _listen_for_link!(each)
    end
    _relink!(group)
    return nothing
end

"""
    _colours_by_values(plot) -> Bool

Return whether `plot`, which keeps a link group, colours by values, the one kind
[`linkcolors!`](@ref) links.
"""
_colours_by_values(plot) = _link_cell(plot).kind === :values

"""
    _linked_plot(given) -> Makie.AbstractPlot

Return the plot [`linkcolors!`](@ref) links for `given`: a plot itself, and the plot of
what a figure returns.
"""
_linked_plot(plot::Makie.AbstractPlot) = plot
_linked_plot(drawn::Union{Makie.FigureAxisPlot,Makie.AxisPlot}) = drawn.plot

"""
    _link_cell(plot) -> _LinkCell

Return the cell holding `plot`'s link group, as [`_keep_link_group!`](@ref) gave it.
"""
_link_cell(plot) = Makie.to_value(plot.link_group)

"""
    _merged_group(plots) -> Vector{WeakRef}

Return one link group holding every plot of the groups of `plots`, each once, in the order
met, and none deleted from its figure.
"""
function _merged_group(plots)
    merged = WeakRef[]
    for plot in plots, member in _drawn_members(_link_cell(plot).group)
        any(ref -> ref.value === member, merged) || push!(merged, WeakRef(member))
    end
    return merged
end

"""
    _drawn_members(group::Vector{WeakRef}) -> Vector{Any}

Return the plots of the link group `group` still drawn in a figure, as
[`_in_figure`](@ref) tells, in its order: a plot deleted, or gone, is left out.
"""
function _drawn_members(group::Vector{WeakRef})
    return Any[ref.value for ref in group if ref.value !== nothing && _in_figure(ref.value)]
end

"""
    _in_figure(plot) -> Bool

Return whether `plot` is still drawn: held by the scene or the plot it was drawn into, and
that one in turn, up to a scene. A plot deleted from its axis is not.
"""
function _in_figure(plot)
    parent = plot.parent
    holds = parent isa Makie.Scene || parent isa Makie.AbstractPlot
    holds && any(child -> child === plot, parent.plots) || return false
    return parent isa Makie.Scene || _in_figure(parent)
end

"""
    _relink!(group::Vector{WeakRef})

Give every plot of the link group `group` still drawn the span of all their values as the
span it colours over, its `linked_span`; nothing for a plot alone in its group.
"""
function _relink!(group::Vector{WeakRef})
    length(group) > 1 || return nothing
    drawn = _drawn_members(group)
    isempty(drawn) && return nothing
    (; low, high) = _joined_span(_spans(drawn))
    foreach(each -> (each.linked_span = (low, high)), drawn)
    return nothing
end

"""
    _check_linkable(plot)

Throw `ArgumentError` for a `plot` that keeps no link group, as
[`_keep_link_group!`](@ref) gives one, naming its function and saying what
[`linkcolors!`](@ref) links.
"""
function _check_linkable(plot)
    haskey(plot, :link_group) && _link_cell(plot) isa _LinkCell && return nothing
    return throw(
        ArgumentError(
            "this $(Makie.plotfunc(plot)) keeps no link group: linkcolors! links " *
            "CalvanaPlots figures that colour by values through a colour range",
        ),
    )
end

"""
    _UNLINKED_KINDS

How a warning says a plot colours, for each kind [`_color_kind`](@ref) names that
[`linkcolors!`](@ref) leaves unlinked.
"""
const _UNLINKED_KINDS = (;
    categories="colours by categories, not by values",
    one="is drawn in one colour, not coloured by values",
)

"""
    _warn_unlinked(plot, others_linked::Bool)

Warn that [`linkcolors!`](@ref) leaves `plot` unlinked, naming its function and how it
colours, and, where `others_linked`, that the other plots given are linked.
"""
function _warn_unlinked(plot, others_linked::Bool)
    how = _UNLINKED_KINDS[_link_cell(plot).kind]
    others = others_linked ? "; the others are linked" : ""
    @warn "linkcolors!: this $(Makie.plotfunc(plot)) $how: it has no range to share, " *
        "and is left unlinked$others"
    return nothing
end

"""
    _spans(plots) -> Vector{NamedTuple}

Return the span of the values each of `plots` colours, its `value_span`.
"""
_spans(plots) = [Makie.to_value(each.value_span) for each in plots]

"""
    _span(own::NamedTuple, linked) -> NamedTuple

Return the span a plot's colours are worked out over: `linked`, `(low, high)` as
[`linkcolors!`](@ref) sets it, and `own` where it is `nothing`.
"""
_span(own::NamedTuple, ::Nothing) = own
function _span(::NamedTuple, linked::Tuple{Real,Real})
    return (; low=Float64(linked[1]), high=Float64(linked[2]))
end

"""
    _quantity_name(quantity) -> String

Return how a message names `quantity` shown in its unit, `Temperature in °C`, and plain
numbers, `nothing`, as such.
"""
_quantity_name(quantity::Quantity) = "$(quantity.label) in $(quantity.unit)"
_quantity_name(::Nothing) = "plain numbers"
