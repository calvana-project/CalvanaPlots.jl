# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The 3D view of a chip's stack, drawn by Makie from what `stack_geometry` computes.

"""
    stackplot3d(layers::AbstractVector{LayerGeometry}; figure=(;), axis=(;),
                <keyword arguments>)
    stackplot3d(chip::CompiledChip, catalog::CompiledCatalog; <keyword arguments>)
    stackplot3d(position::GridPosition, args...; <keyword arguments>)
    stackplot3d!(scene, args...; <keyword arguments>)

Draw a chip's *Layers* in 3D, each *Tile* a box from its *Layer*'s bottom face to its top
face, from what [`stack_geometry`](@ref) returns, or from the `chip` and `catalog` that
`compile_chip` returns. `stackplot3d` returns the figure, made with the attributes
`figure`, an `LScene` to rotate and zoom, made with the attributes `axis`, and the plot,
with its key beside the scene: a colour bar of its values, or a legend of its categories.
Given a `position`, such as `figure[1, 2]`, it draws there and returns the scene and the
plot. `stackplot3d!` draws into an existing `LScene` and returns the plot, updating the
key of a scene a figure made, and drawing none beside a scene of the caller's.

Each *Layer* with *Tiles* is one mesh, whatever their number; a *Layer* with none draws
nothing. A *Layer* held at a fixed temperature, such as the ambient air, is hidden unless
`show_fixed` is set, since drawn opaque it covers the chip. A change of any attribute
reaches the meshes; a new set of *Layers* needs a new plot. A value is checked where the
plot is made; one given later is checked when the plot is next drawn, which is where its
error appears.

# Colouring by a value per *Tile*

`color` takes one colour for every *Tile*, or a vector of numbers mapped through `colormap`:
one per *Tile*, in *Tile* number order, or one per state, as a run's temperatures come,
which leaves each *Boundary Tile* in `nan_color`, as it does any `NaN`. Left out, the
colormap is the one the package's style gives `quantity`; a Makie Theme's colormap does not
reach it. The colours span, the first that
applies:

- `colorrange`, where one is given;
- the range of the values of the *Tiles* drawn, where `relative` is set, or the style gives
  `quantity` no fixed range; kept symmetric about zero for a difference or a margin;
- the fixed range the style gives `quantity`, whatever the values, so that two views of one
  quantity compare: [`TEMPERATURE`](@ref) spans 0 to 120 °C.

`quantity`, a [`Quantity`](@ref), says what the values are, and `units` the system of units
the view works in, as `Quantity` says: `:plot`, the default, or `:engine`; left out by
`stackplot3d!` in a scene that holds plots already, theirs. The values and
`colorrange` are in its unit of the quantity: with `TEMPERATURE`, `85.0` is 85 °C, or, with
`units=:engine`, `358.15` is 358.15 K, coloured and hovered as such.

One range holds for every *Layer*, so a value has the same colour wherever it is drawn.
The key's colour bar shows it, labelled by `quantity` and its unit, and
[`linkcolors!`](@ref) shares it with other plots.

# Colouring by a category per *Tile*

`color` also takes a vector of categories, one per *Tile*, such as names, domains or `true`
and `false`, `nothing` for a *Tile* in none, which is drawn in `nan_color`. Each category
takes a group colour in turn, sorted by name unless `categories` gives their order, as
[`tilemap`](@ref) colours them, so that one category has one colour in both. Hovering a
*Tile* names its category. The key's legend names the categories in that order where
`legend` asks for it: `true` or `false`, or, left out, while they are no more than the
package's style allows a legend beside its axis, $(_STYLE.legend_max_entries); a longer
legend, shown, stands below the scene.

A vector of values can be replaced by another, categories by categories, a colour by
another colour, but `color` keeps the kind it had when the plot was made.

# Arranging the view

The drawn heights need not be true: `thickness_blend` draws each *Layer* between its own
thickness (`0`) and the stack's mean (`1`), each *Layer* on the one it rests on, and
`explode` opens a gap above each; `inverted` draws the stack upside down, the highest
*Layer* lowest, as papers often draw a chip under its heatsink. `hidden` names *Layers* not
to draw, which also leave the colour range. `inset` shrinks every *Tile* by the same length,
from none (`0`) to 9/64 of the shortest side of any rectangle of any *Tile* (`1`).

# Groups

`groups` holds one group number per *Tile*, `0` for a *Tile* in none, such as the *Tiles* of
a selection or of a domain. Each group is outlined just inside its boundary in a colour of
`group_colors` over a dark halo, and named at its centre by `group_names` where given.
`radial` moves the groups apart in the plane, each as one, away from the group
`radial_centre`, or from the centre of the chip; with no groups, each *Tile* moves on its
own, and `radial_centre` is a *Tile*. Every *Tile*'s top and bottom faces are edged in
`edge_color`.

# Hover and selection

With a `DataInspector` on the figure, hovering a *Tile* shows its number, its *Layer*, its
*Leaf* and its value or its category. `selection` holds the *Tiles* selected, outlined as
one shape in `selection_color`; setting it is left to the caller, such as a click handler.

# Coupled *Tiles*

`couplings` holds pairs `(lower, upper)` of *Tiles* coupled vertically, as the engine's
`vertical(chip)` gives them. Each pair whose *Layers* are drawn is joined by a thin line,
from the centre of the area the two share on the lower *Tile*'s face to the same point on
the upper *Tile*'s, so that once the stack is exploded the lines show which *Tile* lies on
which. A line touching a selected *Tile* is drawn stronger; `show_couplings` hides them all.

# Errors

Each is thrown by the call that made the plot. A value set later is checked when the plot is
next drawn, where Makie reports the same message wrapped in an exception of its own.

- `DimensionMismatch` for a vector of values with neither one value per *Tile* nor one per
  state, categories with not one per *Tile*, and `groups` with not one number per *Tile*.
- `ArgumentError` for an `inset` outside `0` to `1`, a `radial_centre` that is no group, and
  a coupling naming a *Tile* the stack does not hold.
- `ArgumentError` for a `quantity` that is not a [`Quantity`](@ref), `units` neither
  `:plot` nor `:engine`, a `legend` neither `true`, `false` nor `nothing`, and a `color`
  changed from one kind to another: one colour, a vector of values, a vector of
  categories.

# Examples
```jldoctest
julia> using CalvanaEngine.Geometry: AARect, AARegion

julia> using Makie: Colorbar, Mesh

julia> regions = [AARegion(AARect(0, 0, 4, 4)), AARegion(AARect(0, 0, 8, 8))];

julia> layers = [
           (name=:DIE, bottom=0.0, thickness=0.7, fixed=false),
           (name=:AMBIENT, bottom=0.7, thickness=1.0, fixed=true),
       ];

julia> stack = stack_geometry(regions, [1, 2], layers);

julia> figure, scene, plot = stackplot3d(  # one value per state
           stack; color=[85.0], quantity=CalvanaPlots.TEMPERATURE
       );

julia> [child.visible[] for child in plot.plots if child isa Mesh]  # the air is hidden
2-element Vector{Bool}:
 1
 0

julia> bar = only(block for block in figure.content if block isa Colorbar);  # the key's

julia> Tuple(bar.limits[]), bar.label[]  # the standard range, not the values'
((0.0, 120.0), "Temperature (°C)")
```
"""
Makie.@recipe StackPlot3D (layers,) begin
    "One colour for every *Tile*, a vector of numbers, or a vector of categories."
    color = _STYLE.tile_color
    "The colormap a vector of values is drawn through; left out, the one `quantity` takes."
    colormap = nothing
    "The range the colours span; left automatic, it follows `quantity` and `relative`."
    colorrange = Makie.automatic
    "The `Quantity` the values are, such as `TEMPERATURE`, or `nothing` for plain numbers."
    quantity = nothing
    "The units the values are in and shown in: `:plot`, the quantity's unit, or `:engine`."
    units = :plot
    "Whether the colours span the range of the values of the *Tiles* drawn."
    relative = false
    "The lowest and highest values of the plots linked by `linkcolors!`, or `nothing`."
    linked_span = nothing
    "The order categories take colours in; left out, sorted by name."
    categories = nothing
    "Whether the key's legend names the categories; left out, where they are few enough."
    legend = nothing
    "The colour of a *Tile* whose value is `NaN`, has no value, or is in no category."
    nan_color = _STYLE.no_value
    "Whether *Layers* held at a fixed temperature, such as the ambient air, are drawn."
    show_fixed = false
    "The names of the *Layers* not drawn."
    hidden = Symbol[]
    "The gap opened between each *Layer* and the one it rests on."
    explode = 0.0
    "How far each *Layer*'s drawn thickness moves from its own (0) to the stack's mean (1)."
    thickness_blend = 0.0
    "Whether the stack is drawn upside down, the highest *Layer* lowest, as papers draw it."
    inverted = false
    "How far each *Tile* is shrunk, from none (0) to the largest inset (1)."
    inset = 0.0
    "Each *Tile*'s group, one number per *Tile*, `0` for none; `nothing` for no groups."
    groups = nothing
    "How far the groups move apart in the plane, as a multiple of their distance."
    radial = 0.0
    "The group the others move away from, a *Tile* with no groups, `nothing` for the chip."
    radial_centre = nothing
    "The colour of the edges of each *Tile*'s top and bottom faces."
    edge_color = _STYLE.stack3d.edge_color
    "The width of the edges of each *Tile*'s top and bottom faces."
    edge_width = _STYLE.stack3d.edge_width
    "The colours of the groups' outlines, taken in turn by group number."
    group_colors = _group_colors()
    "The width of the groups' outlines."
    group_width = _STYLE.stack3d.group_width
    "The colour of the halo under the groups' outlines, setting them off from the *Tiles*."
    group_halo_color = _STYLE.stack3d.group_halo_color
    "Each group's name, by group number, or `nothing` for no names."
    group_names = nothing
    "Whether the groups' names are drawn."
    show_names = true
    "The numbers of the *Tiles* selected, outlined as one shape on each *Layer*."
    selection = Int[]
    "The colour of the selection's outline."
    selection_color = _STYLE.stack3d.selection_color
    "The width of the selection's outline."
    selection_width = _STYLE.stack3d.selection_width
    "Pairs `(lower, upper)` of vertically coupled *Tiles*, joined by lines; or `nothing`."
    couplings = nothing
    "Whether the lines joining coupled *Tiles* are drawn."
    show_couplings = true
    "The colour of the lines joining coupled *Tiles*."
    coupling_color = _STYLE.stack3d.coupling_color
    "The width of the lines joining coupled *Tiles*."
    coupling_width = _STYLE.stack3d.coupling_width
    "The colour of a line that touches a selected *Tile*."
    coupling_highlight_color = _STYLE.stack3d.coupling_highlight_color
    "The width of a line that touches a selected *Tile*."
    coupling_highlight_width = _STYLE.stack3d.coupling_highlight_width
end

"""
    Makie.args_preferred_axis(::Type{<:StackPlot3D}, layers)

Let `stackplot3d(layers)` make an `LScene`, a 3D scene to rotate and zoom, as its axis.
"""
Makie.args_preferred_axis(::Type{<:StackPlot3D}, layers) = Makie.LScene

function stackplot3d(layers::AbstractVector{LayerGeometry}; figure=(;), kwargs...)
    return _figure_form(_stack_in!, figure, layers; kwargs...)
end

function stackplot3d(chip::CompiledChip, catalog::CompiledCatalog; figure=(;), kwargs...)
    return _figure_form(_stack_in!, figure, chip, catalog; kwargs...)
end

function stackplot3d(position::Makie.GridPosition, args...; kwargs...)
    return _position_form(_stack_in!, position, args...; kwargs...)
end

function stackplot3d!(scene::Makie.LScene, layers::AbstractVector{LayerGeometry}; kwargs...)
    return _plot_stack!(scene, (layers,), kwargs)
end

function stackplot3d!(
    scene::Makie.LScene, chip::CompiledChip, catalog::CompiledCatalog; kwargs...
)
    return _plot_stack!(scene, (chip, catalog), kwargs)
end

"""
    _plot_stack!(scene::Makie.LScene, args::Tuple, kwargs) -> StackPlot3D

Draw a 3D view of what `args` give, the *Layers* or a chip and its catalog, into `scene`
with the attributes `kwargs`, in the units of the plots in `scene` where they name none,
refusing a wrong `legend` before anything is drawn, and update the key of a scene a figure
made.
"""
function _plot_stack!(scene, args, kwargs)
    _check_legend(get(kwargs, :legend, nothing))
    attributes = Dict{Symbol,Any}(kwargs)
    attributes[:units] = _joined_units(scene, get(attributes, :units, nothing))
    plot = Makie.plot!(scene, StackPlot3D(args, attributes))
    _keyed(scene) && _refresh_key!(scene)
    return plot
end

"""
    _stack_in!(position, args...; axis=(;), kwargs...) -> Tuple

Draw a 3D view at `position` of what `args` give: an `LScene` with the attributes `axis`,
the view, and its key. Return the scene and the plot.
"""
function _stack_in!(position, args...; axis=(;), kwargs...)
    scene = Makie.LScene(position; axis...)
    plot = stackplot3d!(scene, args...; kwargs...)
    _refresh_key!(scene)
    return scene, plot
end

"""
    _add_to_key!(parts, plot::StackPlot3D, axis)

Add to the key of `axis`, a 3D scene, what reads `plot`'s colours, as
[`_add_tile_colors!`](@ref) adds them.
"""
_add_to_key!(parts, plot::StackPlot3D, axis) = _add_tile_colors!(parts, plot)

"""
    Makie.convert_arguments(::Type{<:StackPlot3D}, chip::CompiledChip,
                            catalog::CompiledCatalog)

Let `stackplot3d(chip, catalog)` draw what `compile_chip` returns, through
[`stack_geometry`](@ref).
"""
function Makie.convert_arguments(
    ::Type{<:StackPlot3D}, chip::CompiledChip, catalog::CompiledCatalog
)
    return (stack_geometry(chip, catalog),)
end

"""
    Makie.plot!(plot::StackPlot3D)

Draw a [`stackplot3d`](@ref): for each *Layer* with *Tiles*, a mesh of their boxes, the
edges and outlines on its faces, and the selection; then the groups' names and the coupling
lines. The values given are checked first, and each derived value is registered in Makie's
compute graph, so that a change of an attribute redraws only what follows from it.
"""
function Makie.plot!(plot::StackPlot3D)
    # The Layers are read once, so the meshes are built once; only the attributes are live,
    # through Makie's compute graph: `map!` registers each derived attribute, and its inputs
    # may change type later, as `quantity` does from `nothing` to a `Quantity`. The graph is
    # lazy and wraps what it throws in an exception of its own, so the values given are
    # checked here first, to fail in the call that gave them with the errors the docstring
    # names.
    stack = plot[1][]
    counts = _tile_counts(stack)
    _check_attributes(
        stack,
        (;
            color=Makie.to_value(plot.color),
            quantity=Makie.to_value(plot.quantity),
            units=Makie.to_value(plot.units),
            inset=Makie.to_value(plot.inset),
            hidden=Makie.to_value(plot.hidden),
            groups=Makie.to_value(plot.groups),
            radial_centre=Makie.to_value(plot.radial_centre),
            couplings=Makie.to_value(plot.couplings),
        ),
    )
    map!(plot.attributes, [:show_fixed, :hidden], :drawn_tiles) do show_fixed, hidden
        _check_hidden(hidden)
        return _drawn_tiles(stack, show_fixed, hidden)
    end
    # One range for every mesh, over the Tiles drawn: each mesh left to its own would span
    # its own values, and one temperature would take a different colour on each Layer.
    _color_tiles!(plot, counts, :drawn_tiles)
    map!(
        plot.attributes, [:explode, :thickness_blend, :inverted], :drawn_levels
    ) do explode, blend, inverted
        levels = _drawn_levels(stack, blend, explode)
        # Upside down, each Layer's drawn bottom is minus its drawn top.
        inverted || return levels
        return [
            (; bottom=(-(level.bottom + level.thickness)), level.thickness) for
            level in levels
        ]
    end
    largest_inset = _largest_inset(stack)
    # A group's outline runs an eighth of the shortest side inside its boundary: inside
    # every Tile's own rectangle, and clear of the outline of the group beside it.
    group_offset = _shortest_side(stack) / 8
    map!(plot.attributes, [:inset], :inset_length) do inset
        _check_inset(inset)
        return inset * largest_inset
    end
    map!(
        plot.attributes,
        [:groups, :radial, :radial_centre, :show_fixed, :hidden],
        :tile_shifts,
    ) do groups, radial, centre, show_fixed, hidden
        drawn = [_is_drawn(geometry, show_fixed, hidden) for geometry in stack]
        # With no groups, each Tile is a group of its own, and the centre a Tile.
        return _group_shifts(
            stack, something(groups, 1:(counts.ntiles)), radial, centre; drawn
        )
    end
    for (code, geometry) in enumerate(stack)
        # Makie cannot draw a mesh of no points, so a Layer with no Tiles gets no mesh.
        isempty(geometry.rects) && continue
        # Which sides of each rectangle touch its own Tile's others never changes, so it is
        # found once here, not at every move of the inset slider.
        touching = _touching_sides(geometry)
        points = Symbol(:layer_points_, code)
        map!(
            plot.attributes, [:drawn_levels, :inset_length, :tile_shifts], points
        ) do levels, inset, shifts
            (; bottom, thickness) = levels[code]
            rects = _inset_rects(geometry, inset, touching)
            return _box_points(
                rects, view(shifts, geometry.tiles), bottom, bottom + thickness
            )
        end
        color = Symbol(:layer_color_, code)
        map!(plot.attributes, [:tile_colors], color) do colors
            colors isa AbstractVector || return colors
            return repeat(colors[geometry.tiles]; inner=_VERTICES_PER_BOX)
        end
        visible = Symbol(:layer_visible_, code)
        map!(plot.attributes, [:show_fixed, :hidden], visible) do show_fixed, hidden
            return _is_drawn(geometry, show_fixed, hidden)
        end
        Makie.mesh!(
            plot,
            plot[points],
            _box_faces(length(geometry.rects));
            color=plot[color],
            colormap=plot.tile_colormap,
            colorrange=plot.tile_colorrange,
            nan_color=plot.nan_color,
            visible=plot[visible],
            inspector_label=(_, vertex, _) -> _tile_hover(plot, geometry, _box_of(vertex)),
        )
        _plot_outlines!(plot, code, geometry, touching, group_offset, plot[visible])
    end
    _plot_names!(plot, stack)
    _plot_couplings!(plot, stack)
    return plot
end

"""
    _plot_couplings!(plot::StackPlot3D, stack::AbstractVector{LayerGeometry})

Draw a line between each pair of coupled *Tiles* whose *Layers* are drawn, those touching
the selection stronger, following the plot's attributes.
"""
function _plot_couplings!(plot, stack::AbstractVector{LayerGeometry})
    map!(plot.attributes, [:couplings], :coupling_anchors) do couplings
        return _coupling_anchors(stack, something(couplings, ()))
    end
    map!(
        plot.attributes,
        [:coupling_anchors, :drawn_levels, :tile_shifts, :show_fixed, :hidden, :selection],
        [:coupling_points, :coupling_selected_points],
    ) do anchors, levels, shifts, show_fixed, hidden, selection
        drawn = [_is_drawn(geometry, show_fixed, hidden) for geometry in stack]
        (; ends, selected) = _coupling_lines(anchors, levels, shifts, drawn, selection)
        points(keep) = [
            Makie.Point3f(point...) for
            (line, chosen) in zip(ends, selected) if keep(chosen) for point in line
        ]
        return points(!), points(identity)
    end
    Makie.linesegments!(
        plot,
        plot.coupling_points;
        color=plot.coupling_color,
        linewidth=plot.coupling_width,
        visible=plot.show_couplings,
        inspectable=false,
    )
    Makie.linesegments!(
        plot,
        plot.coupling_selected_points;
        color=plot.coupling_highlight_color,
        linewidth=plot.coupling_highlight_width,
        visible=plot.show_couplings,
        inspectable=false,
    )
    return nothing
end

# The lines sit on the top and bottom faces, which the meshes also draw; a small depth shift
# towards the viewer keeps them from flickering in and out of the faces as the view turns.
"""
    _LINE_DEPTH_SHIFT

How far the outlines are drawn towards the viewer, in Makie's depth units, so that they show
over the faces they lie on.
"""
const _LINE_DEPTH_SHIFT = -1.0f-4

"""
    _plot_outlines!(plot::StackPlot3D, code, geometry::LayerGeometry, touching,
                    group_offset, visible)

Draw, on the top and bottom faces of the *Layer* coded `code`, the edges of each *Tile*,
each group's outline just inside its boundary over a dark halo, and the selection's outline,
all following the plot's attributes. `touching` is what [`_touching_sides`](@ref) returns
for `geometry`.
"""
function _plot_outlines!(
    plot, code, geometry::LayerGeometry, touching, group_offset, visible
)
    edges = Symbol(:layer_edges_, code)
    map!(
        plot.attributes, [:drawn_levels, :inset_length, :tile_shifts], edges
    ) do levels, inset, shifts
        rects = _inset_rects(geometry, inset, touching)
        (; ends, rects) = _outline(rects, geometry.tiles, 0)
        return _face_points(ends, [shifts[geometry.tiles[k]] for k in rects], levels[code])
    end
    Makie.linesegments!(
        plot,
        plot[edges];
        color=plot.edge_color,
        linewidth=plot.edge_width,
        depth_shift=_LINE_DEPTH_SHIFT,
        inspectable=false,
        visible,
    )
    # A group's outline runs `group_offset` inside its boundary, so that where two groups
    # meet both lines show. The outline's shape depends on the groups alone, and costs the
    # square of a group's rectangles to find, so it is found only when the groups change; a
    # slider moves it.
    shape = Symbol(:layer_group_shape_, code)
    map!(plot.attributes, [:groups], shape) do groups
        groups === nothing &&
            return (; ends=NTuple{2,NTuple{2,Float64}}[], owners=Int[], tiles=Int[])
        owners = [groups[tile] for tile in geometry.tiles]
        (; ends, rects) = _outline(geometry.rects, owners, group_offset)
        return (; ends, owners=owners[rects], tiles=geometry.tiles[rects])
    end
    outline, colours = Symbol(:layer_group_lines_, code), Symbol(:layer_group_colors_, code)
    map!(
        plot.attributes,
        [shape, :drawn_levels, :tile_shifts, :group_colors],
        [outline, colours],
    ) do (; ends, owners, tiles), levels, shifts, palette
        points = _face_points(ends, [shifts[tile] for tile in tiles], levels[code])
        piece_colors = [_group_color(palette, owner) for owner in owners for _ in 1:2]
        return points, [piece_colors; piece_colors]  # the top face's, then the bottom's
    end
    # A dark halo under each group's line keeps its colour apart from the colours of the
    # Tiles it runs over, which a colormap may share.
    halo_width = Symbol(:layer_group_halo_width_, code)
    map!(width -> 2 * width, plot.attributes, [:group_width], halo_width)
    Makie.linesegments!(
        plot,
        plot[outline];
        color=plot.group_halo_color,
        linewidth=plot[halo_width],
        depth_shift=_LINE_DEPTH_SHIFT,
        inspectable=false,
        visible,
    )
    Makie.linesegments!(
        plot,
        plot[outline];
        color=plot[colours],
        linewidth=plot.group_width,
        depth_shift=1.5 * _LINE_DEPTH_SHIFT,
        inspectable=false,
        visible,
    )
    selected = Symbol(:layer_selection_, code)
    map!(
        plot.attributes, [:selection, :drawn_levels, :inset_length, :tile_shifts], selected
    ) do selection, levels, inset, shifts
        chosen = Set(selection)
        owners = [tile in chosen ? 1 : 0 for tile in geometry.tiles]
        any(!iszero, owners) || return Makie.Point3f[]
        (; ends, rects) = _outline(_inset_rects(geometry, inset, touching), owners, 0)
        return _face_points(ends, [shifts[geometry.tiles[k]] for k in rects], levels[code])
    end
    Makie.linesegments!(
        plot,
        plot[selected];
        color=plot.selection_color,
        linewidth=plot.selection_width,
        depth_shift=2 * _LINE_DEPTH_SHIFT,
        inspectable=false,
        visible,
    )
    return nothing
end

"""
    _box_of(vertex::Integer) -> Int

Return the position, among a *Layer*'s rectangles, of the box that the mesh's vertex
`vertex` belongs to.
"""
_box_of(vertex::Integer) = (vertex - 1) ÷ _VERTICES_PER_BOX + 1

"""
    _segment_points(ends, shifts, z::Real) -> Vector{Point3f}

Return the pieces `ends` as the points `linesegments` draws, two per piece, at height `z`,
each piece moved in the plane by its entry in `shifts`.
"""
function _segment_points(ends::AbstractVector, shifts::AbstractVector, z::Real)
    points = Vector{Makie.Point3f}(undef, 2 * length(ends))
    for (k, (((x1, y1), (x2, y2)), (dx, dy))) in enumerate(zip(ends, shifts))
        points[2k - 1] = Makie.Point3f(x1 + dx, y1 + dy, z)
        points[2k] = Makie.Point3f(x2 + dx, y2 + dy, z)
    end
    return points
end

"""
    _face_points(ends, shifts, level) -> Vector{Point3f}

Return the pieces `ends` as the points `linesegments` draws, once on the top face of `level`
and once on its bottom face, in that order; `level` holds the face's `bottom` and
`thickness`.
"""
function _face_points(ends::AbstractVector, shifts::AbstractVector, level)
    top = _segment_points(ends, shifts, level.bottom + level.thickness)
    return append!(top, _segment_points(ends, shifts, level.bottom))
end

"""
    _plot_names!(plot::StackPlot3D, stack::AbstractVector{LayerGeometry})

Draw each group's name at its centre, on the highest top face of the *Layers* drawn that
hold it, following the plot's attributes.
"""
function _plot_names!(plot, stack::AbstractVector{LayerGeometry})
    map!(
        plot.attributes,
        [:groups, :group_names, :drawn_levels, :tile_shifts, :show_fixed, :hidden],
        [:name_positions, :name_texts],
    ) do groups, names, levels, shifts, show_fixed, hidden
        (groups === nothing || names === nothing) && return (Makie.Point3f[], String[])
        centres = _group_centres(stack, groups).groups
        positions, texts = Makie.Point3f[], String[]
        for (group, (x, y)) in sort!(collect(centres))
            checkbounds(Bool, names, group) || continue
            tops = [
                levels[code].bottom + levels[code].thickness for
                (code, geometry) in enumerate(stack) if
                _is_drawn(geometry, show_fixed, hidden) &&
                    any(tile -> groups[tile] == group, geometry.tiles)
            ]
            isempty(tops) && continue
            tile = findfirst(==(group), groups)
            dx, dy = shifts[tile]
            push!(positions, Makie.Point3f(x + dx, y + dy, maximum(tops)))
            push!(texts, string(names[group]))
        end
        return positions, texts
    end
    Makie.text!(
        plot,
        plot.name_positions;
        text=plot.name_texts,
        align=(:center, :center),
        visible=plot.show_names,
        # A name is a label over the view, not a thing in it: drawn over everything, so that
        # the boxes above its group never cut it.
        overdraw=true,
        inspectable=false,
    )
    return nothing
end

"""
    Makie.extract_colormap(plot::StackPlot3D)

Let `Colorbar(figure[1, 2], plot)` show the colours of a [`stackplot3d`](@ref), which every
*Layer*'s mesh shares.
"""
Makie.extract_colormap(plot::StackPlot3D) = Makie.extract_colormap(first(plot.plots))

"""
    _VERTICES_PER_BOX

The number of vertices [`_box_points`](@ref) gives each box: four for each of its six faces.
"""
const _VERTICES_PER_BOX = 24

# Each box has 24 vertices, 4 for each face, rather than 8 shared by its faces: a vertex
# shared by three faces takes the mean of their normals, and the box would be shaded as a
# rounded blob.
"""
    _box_points(rects, shifts, bottom::Real, top::Real) -> Vector{Point3f}

Return the vertices of one box for each rectangle in `rects`, from `bottom` to `top`, each
moved in the plane by its entry in `shifts`: 24 per box, 4 for each face in the order of
[`_BOX_FACES`](@ref). `rects` holds `west`, `south`, `east` and `north` sides, and `shifts`
a pair `(x, y)` for each rectangle.
"""
function _box_points(rects::AbstractVector, shifts::AbstractVector, bottom::Real, top::Real)
    points = Vector{Makie.Point3f}(undef, _VERTICES_PER_BOX * length(rects))
    vertex = 0
    for (rect, (dx, dy)) in zip(rects, shifts)
        xs = (rect.west + dx, rect.east + dx)
        ys = (rect.south + dy, rect.north + dy)
        zs = (bottom, top)
        for quad in _BOX_FACES, (i, j, k) in quad
            vertex += 1
            points[vertex] = Makie.Point3f(xs[i], ys[j], zs[k])
        end
    end
    return points
end

"""
    _box_faces(nboxes::Integer) -> Matrix{Int}

Return the triangles of `nboxes` boxes whose vertices [`_box_points`](@ref) gives, one per
row: two for each face, wound counter-clockwise seen from outside.
"""
function _box_faces(nboxes::Integer)
    faces = Matrix{Int}(undef, 12 * nboxes, 3)
    for quad in 0:(6 * nboxes - 1)
        start = 4 * quad
        faces[2 * quad + 1, :] .= (start + 1, start + 2, start + 3)
        faces[2 * quad + 2, :] .= (start + 1, start + 3, start + 4)
    end
    return faces
end

"""
    _BOX_FACES

The six faces of a box, each as its four corners `(i, j, k)`, where `i`, `j` and `k` pick
the low (1) or high (2) value along x, y and z, in counter-clockwise order seen from
outside.
"""
const _BOX_FACES = (
    ((1, 1, 1), (1, 2, 1), (2, 2, 1), (2, 1, 1)),  # bottom, z low
    ((1, 1, 2), (2, 1, 2), (2, 2, 2), (1, 2, 2)),  # top, z high
    ((1, 1, 1), (2, 1, 1), (2, 1, 2), (1, 1, 2)),  # south, y low
    ((1, 2, 1), (1, 2, 2), (2, 2, 2), (2, 2, 1)),  # north, y high
    ((1, 1, 1), (1, 1, 2), (1, 2, 2), (1, 2, 1)),  # west, x low
    ((2, 1, 1), (2, 2, 1), (2, 2, 2), (2, 1, 2)),  # east, x high
)
