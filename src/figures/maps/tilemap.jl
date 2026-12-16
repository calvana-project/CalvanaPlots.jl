# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The map of one Layer seen from above, drawn by Makie from what `stack_geometry` computes.

"""
    tilemap(layers::AbstractVector{LayerGeometry}, layer::Symbol; <keyword arguments>)
    tilemap(chip::CompiledChip, catalog::CompiledCatalog, layer::Symbol; <keyword arguments>)
    tilemap(run::ChipRun, chip::CompiledChip, layer::Symbol; moment=nothing, time=nothing,
            quantity=TEMPERATURE, <keyword arguments>)
    tilemap(position::GridPosition, args...; <keyword arguments>)
    tilemap!(axis, args...; <keyword arguments>)

Draw the *Layer* named `layer` seen from above, each *Tile* at its region, coloured by a
value or a category. `tilemap` returns the figure, an axis of equal scales, and the plot,
with a colour bar or a legend to its right; given a `position`, such as `figure[1, 2]`, it
draws there and returns the axis and the plot; `tilemap!` draws into an existing axis and
returns the plot. A *Layer* with no *Tile* draws an empty map.

- From `layers`, what [`stack_geometry`](@ref) returns, lengths are drawn in the
  documents' unit; from a `chip`, in the unit that reads best, such as mm.
- From a `run`, the values are its `quantity` at `moment` or at `time`, exactly one of
  them given. `moment` is `:peak`, each *Tile*'s own largest value over the run's *Steps*;
  `:trough`, its smallest; `:average`, its mean over them; `:last`, its last value;
  `:total_peak`, the *Step* at which the chip's total power is largest, for a power; or a
  *Step*'s number. A value that is not finite takes no part in a *Tile*'s peak, trough,
  mean or last value. `time`, in s, is the *Step* whose end is nearest to it, the earlier of
  two equally near. The run's start is not one of its *Steps*. `chip` is the one the run
  was built on. The quantity is [`TEMPERATURE`](@ref), [`POWER`](@ref)
  or [`POWER_DENSITY`](@ref); other values are given with `color` and their `quantity`.

# Colouring

`color` takes one colour for every *Tile*; a vector of numbers, one per *Tile* of the chip
or one per state, as a run's temperatures come, coloured through the colormap and range the
package's style gives `quantity`, as [`stackplot3d`](@ref) does, with a colour bar; or a
vector of categories, one per *Tile*, such as names, domains or `true` and `false`,
`nothing` for a *Tile* in none, each taking a group colour in turn, sorted by name unless
`categories` gives their order. A *Tile* with no value, or in no category, is light grey.

The legend of categories is shown for as many as the package's style allows a legend,
ten, and left out past them; `legend` set to `true` or `false` decides instead. Hovering a
*Tile* names it, its *Leaf*, and its value or its category.

# Outlines

Left out, `groups` outlines every *Leaf* thinly, and outlines and names the *Nodes* of the
first level of the *Leaf* paths that parts the *Layer* in several: `GPU`, `CPU` and `NPU`
where every *Tile* is under `/SoC`. `groups` takes one group number per *Tile*, `0` for
none, with `group_names`; from a `chip`, it takes what [`timeplot`](@ref) takes as a
selection instead: a path such as `"/GPU"`, a domain, or a vector of them, each a group. A
*Tile* in two groups is inside both outlines, so `["/GPU", "/GPU/SM0"]` draws SM0's
outline within the GPU's.

# Errors

- `ArgumentError` for a `layer` the chip does not have, a `quantity` that is not a
  [`Quantity`](@ref), a *Tile* number in `groups` the chip does not hold, and, from a
  run, a `chip` the run was not built on, a `quantity` a map does not read from a run,
  both or neither of `moment` and `time`, a `moment` not among those above, `:total_peak`
  of a quantity that does not add up, such as a temperature or a power density, a `time`
  that is not a finite number or that falls before the run's first *Step* ends or after its
  last, and a run of no *Step*.
- `DimensionMismatch` for values with not one per *Tile* nor one per state, and for
  categories or group numbers with not one per *Tile*.

# Examples
```jldoctest
julia> using CalvanaPlots; using CalvanaPlots: stack_geometry

julia> using CalvanaEngine.Geometry: AARect, AARegion

julia> stack = stack_geometry(
           [AARegion(AARect(0, 0, 1, 1)), AARegion(AARect(1, 0, 3, 1))],
           [1, 1],
           [(name=:DIE, bottom=0.0, thickness=0.1, fixed=false)],
       );

julia> figure, axis, plot = tilemap(stack, :DIE; color=[318.15, 358.15],
                                   quantity=CalvanaPlots.TEMPERATURE);

julia> plot.tile_colorrange[]  # the style's fixed range, in °C
(0.0, 120.0)
```
"""
Makie.@recipe TileMap (layers, layer) begin
    "One colour for every *Tile*, a vector of numbers, or a vector of categories."
    color = _STYLE.tile_color
    "The colormap values are drawn through; left out, the one `quantity` takes."
    colormap = nothing
    "The range the colours span; left automatic, it follows `quantity` and `relative`."
    colorrange = Makie.automatic
    "The `Quantity` the values are, such as `TEMPERATURE`, or `nothing` for plain numbers."
    quantity = nothing
    "Whether the colours span the range of the values of the *Tiles* drawn."
    relative = false
    "The order categories take colours in; left out, sorted by name."
    categories = nothing
    "Whether the legend of categories is shown; left out, where they are few enough."
    legend = nothing
    "The colour of a *Tile* with no value, or in no category."
    nan_color = _STYLE.no_value
    "Each *Tile*'s group, one number per *Tile*, `0` for none, or each group's *Tiles*."
    groups = nothing
    "Each group's name, by group number."
    group_names = nothing
    "The metres in one unit of the documents' lengths, or `nothing` to draw in that unit."
    metres_per_unit = nothing
    "The colour of each *Leaf*'s outline."
    leaf_edge_color = _STYLE.tilemap.leaf_edge_color
    "The width of each *Leaf*'s outline."
    leaf_edge_width = _STYLE.tilemap.leaf_edge_width
    "The colour of each group's outline."
    node_edge_color = _STYLE.tilemap.node_edge_color
    "The width of each group's outline."
    node_edge_width = _STYLE.tilemap.node_edge_width
    "The size of the groups' names."
    name_fontsize = _STYLE.label_fontsize
    "The colour of the halo behind the groups' names."
    name_halo_color = _STYLE.tilemap.name_halo_color
    "The width of the halo behind the groups' names."
    name_halo_width = _STYLE.tilemap.name_halo_width
end

"""
    Makie.plot!(plot::TileMap)

Draw a [`tilemap`](@ref): the *Layer*'s *Tiles* as one mesh, coloured by value or
category, every *Leaf* outlined thinly, and each group outlined and named.
"""
function Makie.plot!(plot::TileMap)
    stack, name = plot[1][], plot[2][]
    geometry = _named_layer(stack, name)
    counts = _tile_counts(stack)
    color = Makie.to_value(plot.color)
    kind = _color_kind(color)
    # The compute graph is lazy and wraps what it throws in an exception of its own, so the
    # values given are checked here first, to fail in the call that gave them.
    _check_quantity(Makie.to_value(plot.quantity))
    kind === :values && _tile_values(color, counts)
    kind === :categories && _check_categories(color, counts)
    _group_members(Makie.to_value(plot.groups), counts.ntiles)
    scale = _map_scale(geometry, Makie.to_value(plot.metres_per_unit)).factor
    map!(plot.attributes, [:color, :quantity], :tile_values) do color, quantity
        _color_kind(color) === kind || throw(
            ArgumentError("`color` changed kind after the plot was made; make a new plot"),
        )
        kind === :values || return nothing
        _check_quantity(quantity)
        return _to_shown_unit!(_tile_values(color, counts), quantity)
    end
    map!(
        plot.attributes, [:tile_values, :colorrange, :quantity, :relative], :tile_colorrange
    ) do values, given, quantity, relative
        values === nothing && return (0.0, 1.0)
        given = given isa Makie.Automatic ? nothing : given
        return _color_range(values, unique(geometry.tiles), given, quantity, relative)
    end
    map!(plot.attributes, [:colormap, :quantity], :tile_colormap) do colormap, quantity
        return something(colormap, _look(quantity).colormap)
    end
    map!(
        plot.attributes, [:color, :tile_values, :categories, :nan_color], :vertex_colors
    ) do color, values, order, nan_color
        per_rect = if kind === :values
            values[geometry.tiles]
        elseif kind === :categories
            _check_categories(color, counts)
            (; indices) = _category_order(color, order)
            palette = _group_colors()
            [
                k == 0 ? Makie.to_color(nan_color) : palette[mod1(k, length(palette))]
                for k in indices[geometry.tiles]
            ]
        else
            fill(Makie.to_color(color), length(geometry.rects))
        end
        return repeat(per_rect; inner=4)
    end
    isempty(geometry.rects) && return plot
    Makie.mesh!(
        plot,
        _rect_points(geometry.rects, scale),
        _rect_faces(length(geometry.rects));
        color=plot.vertex_colors,
        colormap=plot.tile_colormap,
        colorrange=plot.tile_colorrange,
        nan_color=plot.nan_color,
        shading=Makie.NoShading,
        inspector_label=(_, vertex, _) -> _map_label(plot, geometry, (vertex - 1) ÷ 4 + 1),
    )
    _plot_map_outlines!(plot, geometry, scale, counts.ntiles)
    return plot
end

"""
    _map_label(plot::TileMap, geometry::LayerGeometry, rect::Integer) -> String

Return what hovering the `rect`-th rectangle of a map shows: its *Tile*, its *Layer*, its
*Leaf*, and its value or its category.
"""
function _map_label(plot, geometry::LayerGeometry, rect::Integer)
    color = Makie.to_value(plot.color)
    _color_kind(color) === :categories || return _tile_label(
        geometry, rect, Makie.to_value(plot.tile_values), Makie.to_value(plot.quantity)
    )
    category = color[geometry.tiles[rect]]
    name = category === nothing ? "none" : _category_name(category)
    return _tile_label(geometry, rect, nothing, nothing) * "\ncategory " * name
end

"""
    _named_layer(stack, name::Symbol) -> LayerGeometry

Return the *Layer* of `stack` named `name`; throw `ArgumentError` naming the *Layers* where
none is.
"""
function _named_layer(stack::AbstractVector{LayerGeometry}, name::Symbol)
    index = findfirst(geometry -> geometry.name === name, stack)
    index === nothing || return stack[index]
    names = join((repr(geometry.name) for geometry in stack), ", ")
    return throw(
        ArgumentError("the chip has no Layer $(repr(name)); its Layers are $names")
    )
end

"""
    _color_kind(color) -> Symbol

Return how `color` colours a map: `:values` for a vector of numbers, `:categories` for any
other vector, `true` and `false` among them, `:one` for one colour.
"""
_color_kind(::AbstractVector{Bool}) = :categories
_color_kind(::AbstractVector{<:Real}) = :values
_color_kind(::AbstractVector) = :categories
_color_kind(_) = :one

"""
    _check_categories(categories::AbstractVector, counts)

Throw `DimensionMismatch` for `categories` with not one per *Tile* of the chip.
"""
function _check_categories(categories::AbstractVector, counts::NamedTuple)
    length(categories) == counts.ntiles && return nothing
    return throw(
        DimensionMismatch(
            "$(length(categories)) categories for a chip of $(counts.ntiles) Tiles; " *
            "expected one per Tile, `nothing` for a Tile in none",
        ),
    )
end

"""
    _group_members(groups, ntiles::Integer) -> Union{Vector{Vector{Int}},Nothing}

Return each group's *Tiles*, by group number, from `groups`: one group number per *Tile*,
`0` for none, or each group's *Tiles* already, which may share a *Tile*; `nothing` for no
groups.

Throws `DimensionMismatch` for group numbers with not one per *Tile*, and `ArgumentError`
for a *Tile* a chip of `ntiles` does not hold.
"""
_group_members(::Nothing, ::Integer) = nothing
function _group_members(
    groups::AbstractVector{<:AbstractVector{<:Integer}}, ntiles::Integer
)
    foreach(tiles -> _check_tile_numbers(tiles, ntiles), groups)
    return [Vector{Int}(tiles) for tiles in groups]
end
function _group_members(groups::AbstractVector{<:Integer}, ntiles::Integer)
    length(groups) == ntiles || throw(
        DimensionMismatch(
            "$(length(groups)) group numbers for a chip of $ntiles Tiles; " *
            "expected one per Tile, `0` for a Tile in none",
        ),
    )
    members = [Int[] for _ in 1:maximum(groups; init=0)]
    for (tile, group) in enumerate(groups)
        group == 0 || push!(members[group], tile)
    end
    return members
end

"""
    _map_scale(geometry::LayerGeometry, metres_per_unit)
        -> @NamedTuple{unit::String, factor::Float64}

Return the unit a map of `geometry` draws its lengths in, and the factor a length in the
documents' unit is multiplied by to be drawn in it: the SI unit of metres that reads best
for the *Layer*'s size where `metres_per_unit` is known, and the documents' unit, `""`,
otherwise.
"""
function _map_scale(geometry::LayerGeometry, metres_per_unit)
    metres_per_unit === nothing && return (; unit="", factor=1.0)
    largest = maximum(
        rect -> max(abs(rect.west), abs(rect.east), abs(rect.south), abs(rect.north)),
        geometry.rects;
        init=0.0,
    )
    (; unit, factor) = _si_unit(largest * metres_per_unit, "m")
    return (; unit, factor=metres_per_unit / factor)
end

"""
    _rect_points(rects::AbstractVector{<:AARect}, scale::Real) -> Vector{Makie.Point2f}

Return the four corners of each of `rects`, scaled by `scale`, rectangle after rectangle.
"""
function _rect_points(rects::AbstractVector{<:AARect}, scale::Real)
    points = sizehint!(Makie.Point2f[], 4 * length(rects))
    for rect in rects
        w, s, e, n = scale .* (rect.west, rect.south, rect.east, rect.north)
        push!(
            points,
            Makie.Point2f(w, s),
            Makie.Point2f(e, s),
            Makie.Point2f(e, n),
            Makie.Point2f(w, n),
        )
    end
    return points
end

"""
    _rect_faces(nrects::Integer) -> Matrix{Int}

Return the two triangles of each of `nrects` rectangles, their corners as
[`_rect_points`](@ref) lists them.
"""
function _rect_faces(nrects::Integer)
    faces = Matrix{Int}(undef, 2 * nrects, 3)
    for k in 1:nrects
        first = 4k - 3
        faces[2k - 1, :] .= (first, first + 1, first + 2)
        faces[2k, :] .= (first, first + 2, first + 3)
    end
    return faces
end

"""
    _plot_map_outlines!(plot::TileMap, geometry::LayerGeometry, scale::Real, ntiles::Integer)

Draw every *Leaf*'s outline thinly, and each group's outline and name: the groups given, of
a chip of `ntiles` *Tiles*, or the *Nodes* of the first level of the *Leaf* paths that parts
the *Layer*. A *Tile* in two groups is inside both outlines.
"""
function _plot_map_outlines!(plot, geometry::LayerGeometry, scale::Real, ntiles::Integer)
    leaves = unique(filter(!isnothing, geometry.leaves))
    leaf_owners = [
        leaf === nothing ? 0 : something(findfirst(==(leaf), leaves), 0) for
        leaf in geometry.leaves
    ]
    Makie.linesegments!(
        plot,
        _outline_points(geometry.rects, leaf_owners, scale);
        color=plot.leaf_edge_color,
        linewidth=plot.leaf_edge_width,
        inspectable=false,
    )
    layer_tiles = _tile_counts([geometry]).ntiles
    map!(
        plot.attributes, [:groups, :group_names], [:map_members, :map_group_names]
    ) do groups, names
        members = _group_members(groups, ntiles)
        members === nothing || return members, something(names, String[])
        (; groups, names) = _level_groups([geometry], _splitting_level([geometry]))
        return _group_members(groups, length(groups)), [last(_path_names(n)) for n in names]
    end
    map!(plot.attributes, :map_members, :group_lines) do members
        lines = Makie.Point2f[]
        for tiles in members
            inside = Set(tiles)
            owners = [tile in inside ? 1 : 0 for tile in geometry.tiles]
            append!(lines, _outline_points(geometry.rects, owners, scale))
        end
        return lines
    end
    Makie.linesegments!(
        plot,
        plot.group_lines;
        color=plot.node_edge_color,
        linewidth=plot.node_edge_width,
        inspectable=false,
    )
    map!(
        plot.attributes, [:map_members, :map_group_names], [:name_positions, :name_texts]
    ) do members, names
        positions, texts = Makie.Point2f[], String[]
        for (group, tiles) in enumerate(members)
            checkbounds(Bool, names, group) || continue
            inside = Set(tiles)
            indicator = [tile in inside ? 1 : 0 for tile in 1:layer_tiles]
            centres = _group_centres([geometry], indicator).groups
            haskey(centres, 1) || continue
            x, y = centres[1]
            push!(positions, Makie.Point2f(scale * x, scale * y))
            push!(texts, string(names[group]))
        end
        return positions, texts
    end
    Makie.text!(
        plot,
        plot.name_positions;
        text=plot.name_texts,
        align=(:center, :center),
        fontsize=plot.name_fontsize,
        strokecolor=plot.name_halo_color,
        strokewidth=plot.name_halo_width,
        inspectable=false,
    )
    return nothing
end

"""
    _outline_points(rects, owners, scale::Real) -> Vector{Makie.Point2f}

Return the outline of each owner's rectangles as pairs of points, scaled by `scale`, as
`linesegments` draws them.
"""
function _outline_points(
    rects::AbstractVector, owners::AbstractVector{<:Integer}, scale::Real
)
    (; ends) = _outline(rects, owners, 0)
    return [Makie.Point2f(scale .* point) for piece in ends for point in piece]
end

"""
    Makie.extract_colormap(plot::TileMap)

Let `Colorbar(figure[1, 2], plot)` show the colours of a [`tilemap`](@ref).
"""
Makie.extract_colormap(plot::TileMap) = Makie.extract_colormap(first(plot.plots))

"""
    Makie.args_preferred_axis(::Type{<:TileMap}, layers, layer)

Let `tilemap(layers, layer)` draw into a 2D `Axis`.
"""
Makie.args_preferred_axis(::Type{<:TileMap}, layers, layer) = Makie.Axis

function tilemap(
    layers::AbstractVector{LayerGeometry}, layer::Symbol; figure=(;), axis=(;), kwargs...
)
    return _tilemap_figure(figure, axis, _map_arguments(layers, layer; kwargs...)...)
end

function tilemap(
    chip::CompiledChip,
    catalog::CompiledCatalog,
    layer::Symbol;
    figure=(;),
    axis=(;),
    kwargs...,
)
    return _tilemap_figure(figure, axis, _map_arguments(chip, catalog, layer; kwargs...)...)
end

function tilemap(
    run::ChipRun, chip::CompiledChip, layer::Symbol; figure=(;), axis=(;), kwargs...
)
    return _tilemap_figure(figure, axis, _map_arguments(run, chip, layer; kwargs...)...)
end

function tilemap(position::Makie.GridPosition, args...; axis=(;), kwargs...)
    layout = Makie.GridLayout(position)
    return Makie.AxisPlot(
        _tilemap_in!(layout, axis, _map_arguments(args...; kwargs...)...)...
    )
end

function tilemap!(
    axis, chip::CompiledChip, catalog::CompiledCatalog, layer::Symbol; kwargs...
)
    (layers, name, attributes) = _map_arguments(chip, catalog, layer; kwargs...)
    return tilemap!(axis, layers, name; attributes...)
end

function tilemap!(axis, run::ChipRun, chip::CompiledChip, layer::Symbol; kwargs...)
    (layers, name, attributes) = _map_arguments(run, chip, layer; kwargs...)
    return tilemap!(axis, layers, name; attributes...)
end

"""
    _map_arguments(args...; kwargs...) -> Tuple

Return what a map is drawn with, from what a caller gives: the *Layers*, the *Layer*'s name,
and the attributes. From a `chip`, the attributes gain its unit of length and, where
`groups` is a selection, each group's *Tiles* and name; from a `run`, its values at
`moment` or `time`.
"""
function _map_arguments(layers::AbstractVector{LayerGeometry}, layer::Symbol; kwargs...)
    return (layers, layer, (; kwargs...))
end
function _map_arguments(
    chip::CompiledChip, catalog::CompiledCatalog, layer::Symbol; groups=nothing, kwargs...
)
    attributes = Dict{Symbol,Any}(kwargs)
    attributes[:metres_per_unit] = metres_per_unit(chip)
    if groups !== nothing
        selected = _tile_groups(catalog, groups)
        members = [Int[] for _ in selected.names]
        for (tile, group) in zip(selected.tiles, selected.groups)
            push!(members[group], tile)
        end
        attributes[:groups] = members
        attributes[:group_names] = selected.names
    end
    return (stack_geometry(chip, catalog), layer, (; attributes...))
end
function _map_arguments(
    run::ChipRun,
    chip::CompiledChip,
    layer::Symbol;
    moment=nothing,
    time=nothing,
    quantity::Quantity=TEMPERATURE,
    kwargs...,
)
    moment = _resolve_moment(moment, time, Simulation.times(run))
    color = _map_values(run, chip, quantity, moment)
    return _map_arguments(chip, run.catalog, layer; color, quantity, kwargs...)
end

"""
    _tilemap_figure(figure, axis, layers, layer, attributes) -> Makie.FigureAxisPlot

Make a figure with the attributes `figure`, and draw a map in its first cell with an axis of
the attributes `axis`.
"""
function _tilemap_figure(figure, axis, layers, layer, attributes)
    fig = Makie.Figure(; figure...)
    ax, plot = _tilemap_in!(Makie.GridLayout(fig[1, 1]), axis, layers, layer, attributes)
    return Makie.FigureAxisPlot(fig, ax, plot)
end

"""
    _tilemap_in!(layout, axis, layers, layer, attributes) -> Tuple

Draw a map in `layout`: an axis of equal scales with the attributes `axis` in its first
cell, labelled in the unit lengths are drawn in, and a colour bar or the legend of
categories in the cell to its right. Return the axis and the plot.
"""
function _tilemap_in!(layout, axis, layers, layer, attributes)
    geometry = _named_layer(layers, layer)
    unit = _map_scale(geometry, get(attributes, :metres_per_unit, nothing)).unit
    label(name) = isempty(unit) ? name : "$name ($unit)"
    ax = Makie.Axis(
        layout[1, 1];
        aspect=Makie.DataAspect(),
        xlabel=label("x"),
        ylabel=label("y"),
        axis...,
    )
    plot = tilemap!(ax, layers, layer; attributes...)
    _map_key!(layout[1, 2], plot)
    return ax, plot
end

"""
    _map_key!(position, plot::TileMap)

Put at `position` what reads `plot`'s colours: a colour bar labelled by its quantity for
values, the legend for categories where it is shown, nothing for one colour or an empty
map.
"""
function _map_key!(position, plot)
    isempty(plot.plots) && return nothing
    color = Makie.to_value(plot.color)
    kind = _color_kind(color)
    if kind === :values
        quantity = Makie.to_value(plot.quantity)
        label = quantity === nothing ? "" : "$(quantity.label) ($(quantity.unit))"
        Makie.Colorbar(position, plot; label)
    elseif kind === :categories
        (; names) = _category_order(color, Makie.to_value(plot.categories))
        shown = something(
            Makie.to_value(plot.legend), length(names) <= _STYLE.legend_max_entries
        )
        shown || return nothing
        palette = _group_colors()
        swatches = [
            Makie.PolyElement(; color=palette[mod1(k, length(palette))]) for
            k in eachindex(names)
        ]
        Makie.Legend(position, swatches, names)
    end
    return nothing
end
