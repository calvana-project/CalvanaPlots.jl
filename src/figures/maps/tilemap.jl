# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The map of one Layer seen from above, drawn by Makie from what `stack_geometry` computes.

"""
    tilemap(layers::AbstractVector{LayerGeometry}, layer::Symbol; <keyword arguments>)
    tilemap(chip::CompiledChip, catalog::CompiledCatalog, layer::Symbol; <keyword arguments>)
    tilemap(run::ChipRun, chip::CompiledChip, layer::Symbol; moment, quantity=TEMPERATURE,
            <keyword arguments>)
    tilemap!(axis, layers, layer; <keyword arguments>)

Draw the *Layer* named `layer` seen from above, each *Tile* at its region, coloured by a
value or a category. `tilemap` returns the figure, an axis of equal scales, and the plot,
with a colour bar or a legend to its right; `tilemap!` draws into an existing axis and
returns the plot.

- From `layers`, what [`stack_geometry`](@ref) returns, lengths are drawn in the
  documents' unit; from a `chip`, in the unit that reads best, such as mm.
- From a `run`, the values are its `quantity` at `moment`: `:peak`, each *Tile*'s own
  largest value over the run's *Steps*; `:average`, each *Tile*'s mean over them; `:last`,
  the last *Step*; or a *Step*'s number. `chip` is the one the run was built on. The
  quantity is [`TEMPERATURE`](@ref), [`POWER`](@ref) or [`POWER_DENSITY`](@ref); other
  values are given with `color` and their `quantity`.

# Colouring

`color` takes one colour for every *Tile*; a vector of numbers, one per *Tile* of the chip
or one per state, as a run's temperatures come, coloured through the colormap and range the
package's style gives `quantity`, as [`stackplot3d`](@ref) does, with a colour bar; or a
vector of categories, one per *Tile*, such as names or domains, `nothing` for a *Tile* in
none, each taking a group colour in turn, sorted by name unless `categories` gives their
order, with a legend. A *Tile* with no value, or in no category, is light grey.

# Outlines

Left out, `groups` outlines every *Leaf* thinly, and outlines and names the blocks of the
first level of the *Leaf* paths that parts the *Layer* in several: `GPU`, `CPU` and `NPU`
where every *Tile* is under `/SoC`. `groups` takes one group number per *Tile*, `0` for
none, with `group_names`; from a `chip`, it takes what [`timeplot`](@ref) takes as a
selection instead: a path such as `"/GPU"`, a domain, or a vector of them, each a group.

# Errors

- `ArgumentError` for a `layer` the chip does not have, a `quantity` that is not a
  [`Quantity`](@ref), and, from a run, a `chip` the run was not built on, a `quantity` a
  map does not read from a run, a `moment` not among those above, and a run of no *Step*.
- `DimensionMismatch` for a vector of values or categories with not one per *Tile*, or for
  values with not one per *Tile* nor one per state.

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
    "The colour of a *Tile* with no value, or in no category."
    nan_color = _STYLE.no_value
    "Each *Tile*'s group, one number per *Tile*, `0` for none; left out, the blocks."
    groups = nothing
    "Each group's name, by group number; left out with `groups`, the blocks' names."
    group_names = nothing
    "The metres in one unit of the documents' lengths, or `nothing` to draw in that unit."
    metres_per_unit = nothing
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
    _check_quantity(Makie.to_value(plot.quantity))
    kind = _color_kind(Makie.to_value(plot.color))
    # The compute graph is lazy and wraps what it throws in an exception of its own, so the
    # values given are checked here first, to fail in the call that gave them.
    kind === :values && _tile_values(Makie.to_value(plot.color), counts)
    kind === :categories && _check_categories(Makie.to_value(plot.color), counts)
    scale = _map_scale(geometry, Makie.to_value(plot.metres_per_unit)).factor
    map!(
        plot.attributes, [:color, :quantity, :categories], :tile_values
    ) do color, quantity, order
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
    Makie.mesh!(
        plot,
        _rect_points(geometry.rects, scale),
        _rect_faces(length(geometry.rects));
        color=plot.vertex_colors,
        colormap=plot.tile_colormap,
        colorrange=plot.tile_colorrange,
        nan_color=plot.nan_color,
        shading=Makie.NoShading,
        inspector_label=(_, vertex, _) -> _tile_label(
            geometry,
            (vertex - 1) ÷ 4 + 1,
            Makie.to_value(plot.tile_values),
            Makie.to_value(plot.quantity),
        ),
    )
    _plot_map_outlines!(plot, stack, geometry, scale)
    return plot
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
other vector, `:one` for one colour.
"""
_color_kind(color::AbstractVector{<:Real}) = :values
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
    _rect_points(rects, scale::Real) -> Vector{Makie.Point2f}

Return the four corners of each of `rects`, scaled by `scale`, rectangle after rectangle.
"""
function _rect_points(rects::AbstractVector, scale::Real)
    points = Vector{Makie.Point2f}(undef, 4 * length(rects))
    for (k, rect) in enumerate(rects)
        w, s, e, n = scale .* (rect.west, rect.south, rect.east, rect.north)
        points[(4k - 3):(4k)] .= (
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
    _plot_map_outlines!(plot::TileMap, stack, geometry::LayerGeometry, scale::Real)

Draw every *Leaf*'s outline thinly, and each group's outline and name: the groups given, or
the blocks of the first level of the *Leaf* paths that parts the *Layer*.
"""
function _plot_map_outlines!(plot, stack, geometry::LayerGeometry, scale::Real)
    leaves = unique(filter(!isnothing, geometry.leaves))
    leaf_owners = [
        leaf === nothing ? 0 : findfirst(==(leaf), leaves) for leaf in geometry.leaves
    ]
    Makie.linesegments!(
        plot,
        _outline_points(geometry.rects, leaf_owners, scale);
        color=_STYLE.tilemap.leaf_edge_color,
        linewidth=_STYLE.tilemap.leaf_edge_width,
        inspectable=false,
    )
    map!(
        plot.attributes, [:groups, :group_names], [:map_groups, :map_group_names]
    ) do groups, names
        groups === nothing || return groups, something(names, String[])
        (; groups, names) = _level_groups([geometry], _splitting_level([geometry]))
        return groups, [last(_path_names(name)) for name in names]
    end
    map!(plot.attributes, :map_groups, :group_lines) do groups
        return _outline_points(
            geometry.rects, [groups[tile] for tile in geometry.tiles], scale
        )
    end
    Makie.linesegments!(
        plot,
        plot.group_lines;
        color=_STYLE.tilemap.block_edge_color,
        linewidth=_STYLE.tilemap.block_edge_width,
        inspectable=false,
    )
    map!(
        plot.attributes, [:map_groups, :map_group_names], [:name_positions, :name_texts]
    ) do groups, names
        centres = _group_centres(
            [geometry], _resized(groups, _tile_counts([geometry]).ntiles)
        )
        positions, texts = Makie.Point2f[], String[]
        for (group, (x, y)) in sort!(collect(centres.groups))
            checkbounds(Bool, names, group) || continue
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
        fontsize=_STYLE.label_fontsize,
        strokecolor=_STYLE.tilemap.name_halo_color,
        strokewidth=_STYLE.tilemap.name_halo_width,
        inspectable=false,
    )
    return nothing
end

"""
    _resized(groups::AbstractVector{<:Integer}, ntiles::Integer) -> Vector{Int}

Return `groups`, one group number per *Tile* of the chip, cut or padded with `0` to the
`ntiles` *Tiles* one *Layer*'s numbers reach.
"""
function _resized(groups::AbstractVector{<:Integer}, ntiles::Integer)
    return [tile <= length(groups) ? Int(groups[tile]) : 0 for tile in 1:ntiles]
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

function tilemap(
    layers::AbstractVector{LayerGeometry}, layer::Symbol; figure=(;), axis=(;), kwargs...
)
    return _tilemap_figure(figure, axis, layers, layer; kwargs...)
end

function tilemap(
    chip::CompiledChip,
    catalog::CompiledCatalog,
    layer::Symbol;
    figure=(;),
    axis=(;),
    kwargs...,
)
    return _tilemap_figure(
        figure, axis, _chip_map_arguments(chip, catalog, layer; kwargs...)...
    )
end

function tilemap(
    run::ChipRun,
    chip::CompiledChip,
    layer::Symbol;
    moment,
    quantity::Quantity=TEMPERATURE,
    figure=(;),
    axis=(;),
    kwargs...,
)
    color = _map_values(run, chip, quantity, moment)
    arguments = _chip_map_arguments(chip, run.catalog, layer; color, quantity, kwargs...)
    return _tilemap_figure(figure, axis, arguments...)
end

function tilemap!(
    axis, chip::CompiledChip, catalog::CompiledCatalog, layer::Symbol; kwargs...
)
    (layers, name, attributes) = _chip_map_arguments(chip, catalog, layer; kwargs...)
    return tilemap!(axis, layers, name; attributes...)
end

"""
    _chip_map_arguments(chip, catalog, layer; groups=nothing, kwargs...)

Return the arguments a map of `chip`'s *Layer* `layer` is drawn with: its *Layers*, the
*Layer*'s name, and the attributes, with the unit of length and, where `groups` is a
selection, each *Tile*'s group and the groups' names.
"""
function _chip_map_arguments(chip, catalog, layer::Symbol; groups=nothing, kwargs...)
    attributes = Dict{Symbol,Any}(kwargs)
    attributes[:metres_per_unit] = metres_per_unit(chip)
    if groups !== nothing
        selected = _tile_groups(catalog, groups)
        numbers = zeros(Int, ntiles(chip))
        for (tile, group) in zip(selected.tiles, selected.groups)
            numbers[tile] = group
        end
        attributes[:groups] = numbers
        attributes[:group_names] = selected.names
    end
    return (stack_geometry(chip, catalog), layer, (; attributes...))
end

"""
    _tilemap_figure(figure, axis, layers, layer, attributes) -> Makie.FigureAxisPlot

Make a figure with the attributes `figure`, an axis of equal scales with the attributes
`axis`, draw `tilemap!` there, and put a colour bar, or the legend of categories, to its
right.
"""
function _tilemap_figure(figure, axis, layers, layer, attributes=(;); kwargs...)
    attributes = merge(attributes, kwargs)
    fig = Makie.Figure(; figure...)
    geometry = _named_layer(layers, layer)
    unit = _map_scale(geometry, get(attributes, :metres_per_unit, nothing)).unit
    label(name) = isempty(unit) ? name : "$name ($unit)"
    ax = Makie.Axis(
        fig[1, 1]; aspect=Makie.DataAspect(), xlabel=label("x"), ylabel=label("y"), axis...
    )
    plot = tilemap!(ax, layers, layer; attributes...)
    _map_key!(fig[1, 2], plot)
    return Makie.FigureAxisPlot(fig, ax, plot)
end

"""
    _map_key!(position, plot::TileMap)

Put to `plot`'s right what reads its colours: a colour bar labelled by its quantity for
values, a legend for categories, nothing for one colour.
"""
function _map_key!(position, plot)
    color = Makie.to_value(plot.color)
    kind = _color_kind(color)
    if kind === :values
        quantity = Makie.to_value(plot.quantity)
        label = quantity === nothing ? "" : "$(quantity.label) ($(quantity.unit))"
        Makie.Colorbar(position, plot; label)
    elseif kind === :categories
        (; names) = _category_order(color, Makie.to_value(plot.categories))
        palette = _group_colors()
        swatches = [
            Makie.PolyElement(; color=palette[mod1(k, length(palette))]) for
            k in eachindex(names)
        ]
        Makie.Legend(position, swatches, names)
    end
    return nothing
end

"""
    Makie.args_preferred_axis(::Type{<:TileMap}, layers, layer)

Let `tilemap(layers, layer)` draw into a 2D `Axis`.
"""
Makie.args_preferred_axis(::Type{<:TileMap}, layers, layer) = Makie.Axis
