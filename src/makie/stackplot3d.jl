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
nothing. A change of `color` or `show_fixed` reaches the meshes; a new set of *Layers* needs a
new plot. A *Layer* held at a fixed
temperature, such as the ambient air, is hidden unless `show_fixed` is set, since drawn opaque
it covers the chip.

# Examples
```jldoctest
julia> using CalvanaEngine.Geometry: AARect, AARegion

julia> regions = [AARegion(AARect(0, 0, 4, 4)), AARegion(AARect(0, 0, 8, 8))];

julia> layers = [
           (name=:DIE, bottom=0.0, thickness=0.7, fixed=false),
           (name=:AMBIENT, bottom=0.7, thickness=1.0, fixed=true),
       ];

julia> figure, scene, plot = stackplot3d(stack_geometry(regions, [1, 2], layers));

julia> [mesh.visible[] for mesh in plot.plots]  # the ambient air is hidden
2-element Vector{Bool}:
 1
 0
```
"""
Makie.@recipe StackPlot3D (layers,) begin
    "The colour of every *Tile*."
    color = :gray75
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
    # The Layers are read once, so the meshes are built once; only the attributes are live.
    # Makie cannot draw a mesh of no points, so a Layer with no Tiles gets no mesh.
    for geometry in plot[1][]
        isempty(geometry.rects) && continue
        (; points, faces) = _box_mesh(geometry)
        visible = Makie.lift(show -> show || !geometry.fixed, plot.show_fixed)
        Makie.mesh!(plot, points, faces; color=plot.color, visible)
    end
    return plot
end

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
