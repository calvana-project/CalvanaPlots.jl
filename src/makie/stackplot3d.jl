# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The 3D view of a chip's stack, drawn by Makie from what `stack_geometry` computes.

"""
    stackplot3d(layers::AbstractVector{LayerGeometry}; <keyword arguments>)
    stackplot3d(chip::CompiledChip, catalog::CompiledCatalog; <keyword arguments>)
    stackplot3d!(scene, layers; <keyword arguments>)

Draw a chip's *Layers* in 3D, each *Tile* a box from its *Layer*'s bottom face to its top face,
from what [`stack_geometry`](@ref) returns, or from the `chip` and `catalog` that `compile_chip`
returns. `stackplot3d` returns the figure, an `LScene` to rotate and zoom, and the plot;
`stackplot3d!` draws into an existing scene and returns the plot.

Each *Layer* with *Tiles* is one mesh, whatever their number; a *Layer* with none draws
nothing. A *Layer* held at a fixed temperature, such as the ambient air, is hidden unless
`show_fixed` is set, since drawn opaque it covers the chip. A change of any attribute reaches
the meshes; a new set of *Layers* needs a new plot.

# Colouring by a value per *Tile*

`color` takes one colour for every *Tile*, or a vector of numbers mapped through `colormap`:
one per *Tile*, in *Tile* number order, or one per state, as a run's temperatures come, which
leaves each *Boundary Tile* in `nan_color`, as it does any `NaN`. The colours span, the first
that applies:

- `colorrange`, where one is given;
- the range of the values of the *Tiles* drawn, where `relative` is set or no `quantity` is
  named;
- the standard range of `quantity`, fixed whatever the values, so that two views of one
  quantity compare: `:temperature` is `(0, 120)`, in °C.

One range holds for every *Layer*, so a value has the same colour wherever it is drawn.
`Colorbar(figure[1, 2], plot)` shows it. A vector can be replaced by another, a colour by
another colour, but `color` keeps the kind it had when the plot was made.

# Errors
- `DimensionMismatch` for a vector with neither one value per *Tile* nor one per state.
- `ArgumentError` for a `quantity` with no standard range, and for a `color` changed from one
  colour to a vector of values or back.

# Examples
```jldoctest
julia> using CalvanaEngine.Geometry: AARect, AARegion

julia> regions = [AARegion(AARect(0, 0, 4, 4)), AARegion(AARect(0, 0, 8, 8))];

julia> layers = [
           (name=:DIE, bottom=0.0, thickness=0.7, fixed=false),
           (name=:AMBIENT, bottom=0.7, thickness=1.0, fixed=true),
       ];

julia> stack = stack_geometry(regions, [1, 2], layers);

julia> figure, scene, plot = stackplot3d(stack; color=[85.0]);  # one value per state

julia> [mesh.visible[] for mesh in plot.plots]  # the ambient air is hidden
2-element Vector{Bool}:
 1
 0

julia> plot.quantity = :temperature;

julia> using Makie: Colorbar

julia> Tuple(Colorbar(figure[1, 2], plot).limits[])  # the standard range, not the values'
(0.0, 120.0)
```
"""
Makie.@recipe StackPlot3D (layers,) begin
    "One colour for every *Tile*, or a vector of numbers: one per *Tile*, or one per state."
    color = :gray75
    "The colormap a vector of values is drawn through."
    colormap = @inherit colormap :viridis
    "The range the colours span; left automatic, it follows `quantity` and `relative`."
    colorrange = Makie.automatic
    "The quantity the values are, such as `:temperature`, whose standard range they span."
    quantity = nothing
    "Whether the colours span the range of the values of the *Tiles* drawn."
    relative = false
    "The colour of a *Tile* whose value is `NaN`, or has no value."
    nan_color = :gray40
    "Whether *Layers* held at a fixed temperature, such as the ambient air, are drawn."
    show_fixed = false
end

Makie.args_preferred_axis(::Type{<:StackPlot3D}, layers) = Makie.LScene

"""
    Makie.convert_arguments(::Type{<:StackPlot3D}, chip::CompiledChip, catalog::CompiledCatalog)

Let `stackplot3d(chip, catalog)` draw what `compile_chip` returns, through
[`stack_geometry`](@ref).
"""
function Makie.convert_arguments(
    ::Type{<:StackPlot3D}, chip::CompiledChip, catalog::CompiledCatalog
)
    return (stack_geometry(chip, catalog),)
end

function Makie.plot!(plot::StackPlot3D)
    # The Layers are read once, so the meshes are built once; only the attributes are live,
    # through Makie's compute graph: `map!` registers each derived attribute, and its inputs
    # may change type later, as `quantity` does from `nothing` to a name.
    stack = plot[1][]
    counts = _tile_counts(stack)
    by_values = Makie.to_value(plot.color) isa AbstractVector
    map!(plot.attributes, [:color], :tile_values) do color
        (color isa AbstractVector) == by_values || throw(
            ArgumentError(
                "`color` was $(by_values ? "a vector of values" : "one colour") when the " *
                "plot was made and cannot become $(by_values ? "one colour" : "a vector of values"); make a new plot",
            ),
        )
        return by_values ? _tile_values(color, counts) : nothing
    end
    # The graph is lazy: read the values once, so that a wrong vector fails in the call that
    # gave it rather than at the first render.
    Makie.to_value(plot.tile_values)
    map!(show -> _drawn_tiles(stack, show), plot.attributes, [:show_fixed], :drawn_tiles)
    # One range for every mesh: each mesh left to its own would span its own values, and one
    # temperature would take a different colour on each Layer.
    map!(
        plot.attributes,
        [:tile_values, :drawn_tiles, :colorrange, :quantity, :relative],
        :tile_colorrange,
    ) do values, drawn, given, quantity, relative
        values === nothing && return (0.0, 1.0)
        given = given isa Makie.Automatic ? nothing : given
        return _color_range(values, drawn, given, quantity, relative)
    end
    for (code, geometry) in enumerate(stack)
        # Makie cannot draw a mesh of no points, so a Layer with no Tiles gets no mesh.
        isempty(geometry.rects) && continue
        (; points, faces) = _box_mesh(geometry)
        color = Symbol(:layer_color_, code)
        map!(plot.attributes, [:tile_values, :color], color) do values, color
            values === nothing && return color
            return repeat(values[geometry.tiles]; inner=_VERTICES_PER_BOX)
        end
        visible = Symbol(:layer_visible_, code)
        map!(show -> show || !geometry.fixed, plot.attributes, [:show_fixed], visible)
        Makie.mesh!(
            plot,
            points,
            faces;
            color=plot[color],
            colormap=plot.colormap,
            colorrange=plot.tile_colorrange,
            nan_color=plot.nan_color,
            visible=plot[visible],
        )
    end
    return plot
end

"""
    Makie.extract_colormap(plot::StackPlot3D)

Let `Colorbar(figure[1, 2], plot)` show the colours of a [`stackplot3d`](@ref), which every
*Layer*'s mesh shares.
"""
Makie.extract_colormap(plot::StackPlot3D) = Makie.extract_colormap(first(plot.plots))

"""
    _VERTICES_PER_BOX

The number of vertices [`_box_mesh`](@ref) gives each box: four for each of its six faces.
"""
const _VERTICES_PER_BOX = 24

# Each box has 24 vertices, 4 for each face, rather than 8 shared by its faces: a vertex shared
# by three faces takes the mean of their normals, and the box would be shaded as a rounded blob.
"""
    _box_mesh(geometry::LayerGeometry)
        -> @NamedTuple{points::Vector{Point3f}, faces::Matrix{Int}}

Return the boxes of `geometry` as one mesh: 24 vertices for each rectangle in
`geometry.rects`, in
that order, and two triangles for each face, wound counter-clockwise seen from outside.
"""
function _box_mesh(geometry::LayerGeometry)
    points = Makie.Point3f[]
    faces = Matrix{Int}(undef, 12 * length(geometry.rects), 3)
    bottom = geometry.bottom
    top = geometry.bottom + geometry.thickness
    face = 0
    for rect in geometry.rects
        southwest = handle_point(rect, SOUTH_WEST)
        northeast = handle_point(rect, NORTH_EAST)
        xs = (southwest.x, northeast.x)
        ys = (southwest.y, northeast.y)
        zs = (bottom, top)
        for quad in _BOX_FACES
            start = length(points)
            for (i, j, k) in quad
                push!(points, Makie.Point3f(xs[i], ys[j], zs[k]))
            end
            faces[face + 1, :] .= (start + 1, start + 2, start + 3)
            faces[face + 2, :] .= (start + 1, start + 3, start + 4)
            face += 2
        end
    end
    return (; points, faces)
end

"""
    _BOX_FACES

The six faces of a box, each as its four corners `(i, j, k)`, where `i`, `j` and `k` pick the
low (1) or high (2) value along x, y and z, in counter-clockwise order seen from outside.
"""
const _BOX_FACES = (
    ((1, 1, 1), (1, 2, 1), (2, 2, 1), (2, 1, 1)),  # bottom, z low
    ((1, 1, 2), (2, 1, 2), (2, 2, 2), (1, 2, 2)),  # top, z high
    ((1, 1, 1), (2, 1, 1), (2, 1, 2), (1, 1, 2)),  # south, y low
    ((1, 2, 1), (1, 2, 2), (2, 2, 2), (2, 2, 1)),  # north, y high
    ((1, 1, 1), (1, 1, 2), (1, 2, 2), (1, 2, 1)),  # west, x low
    ((2, 1, 1), (2, 2, 1), (2, 2, 2), (2, 1, 2)),  # east, x high
)
