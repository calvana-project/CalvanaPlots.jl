# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# What every test file shares: the names it imports and the helpers it calls. `runtests.jl`
# loads this file into each test file's module before the file runs, and each file runs in a
# module of its own, so nothing one test file defines reaches another.

using CalvanaPlots
using CalvanaPlots: LayerGeometry, stack_geometry
using CalvanaEngine.Geometry: AARect, AARegion
using Makie: Makie

"""
    meshes(plot)

Return the meshes among `plot`'s children: one for each *Layer* drawn, in *Layer* order.
"""
meshes(plot) = filter(child -> child isa Makie.Mesh, plot.plots)

"""
    drawn_area(block) -> Makie.Rect2

Return the area `block` takes in its figure once the figure is laid out: an axis's drawing
area, or a block's whole box.
"""
function drawn_area(block)
    return if block isa Makie.Axis
        block.scene.viewport[]
    else
        block.layoutobservables.computedbbox[]
    end
end

"""
    laid_out(figure) -> figure

Lay `figure` out, as showing it does, and return it.
"""
function laid_out(figure)
    Makie.update_state_before_display!(figure)
    return figure
end

# Two die Tiles (states) and one Tile of ambient air (a Boundary Tile), numbered as compile
# does.
const STACK_WITH_BOUNDARY = stack_geometry(
    [
        AARegion(AARect(0, 0, 2, 2)),
        AARegion(AARect(2, 0, 4, 2)),
        AARegion(AARect(0, 0, 4, 2)),
    ],
    [1, 1, 2],
    [
        (name=:DIE, bottom=0.0, thickness=0.7, fixed=false),
        (name=:AMBIENT, bottom=0.7, thickness=1.0, fixed=true),
    ],
)

# Three die Tiles whose Leaf paths are two and three names deep, and a heat sink Tile with
# none.
const STACK_WITH_LEAVES = stack_geometry(
    [
        AARegion(AARect(0, 0, 1, 1)),
        AARegion(AARect(1, 0, 2, 1)),
        AARegion(AARect(0, 1, 2, 2)),
        AARegion(AARect(-1, -1, 3, 3)),
    ],
    [1, 1, 1, 2],
    [
        (name=:DIE, bottom=0.0, thickness=0.1, fixed=false),
        (name=:SINK, bottom=0.1, thickness=5.0, fixed=false),
    ];
    leaves=["/GPU/SM0/A", "/GPU/SM0/B", "/GPU/IO", nothing],
)
