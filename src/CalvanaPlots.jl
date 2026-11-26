# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

"""
    CalvanaPlots

Plots of what CalvanaEngine describes and runs, drawn with Makie. Load a Makie backend
(GLMakie for a window, WGLMakie for the browser, CairoMakie for files) to display them.

Exports `stackplot3d` and `stackplot3d!`, the 3D view of a chip's stack, and `chipviewer`,
that view with its controls; [`stack_geometry`](@ref) and [`LayerGeometry`](@ref), what the
view draws, are public.
"""
module CalvanaPlots

using CalvanaEngine.Catalog: CompiledCatalog, describe, layername, leafpath
using CalvanaEngine.Compile: CompiledChip, codes, edges, layer, layer_properties, ntiles
using CalvanaEngine.Compile: regions, vertical
using CalvanaEngine.Geometry: AARect, AARegion, shapes
using CalvanaEngine.Vocabulary: ClockDomain, PowerModelType, VoltageDomain
using Makie: Makie

include("data/common/stack_geometry.jl")
include("scene/tile_colors.jl")
include("figures/stack3d/placement.jl")
include("figures/common/outlines.jl")
include("scene/viewer_logic.jl")
include("figures/stack3d/couplings.jl")
include("scene/checks.jl")
include("figures/stack3d/stackplot3d.jl")
include("apps/chipviewer/chipviewer.jl")

# --- the 3D view of a chip's stack ------------------------------------------------------
export stackplot3d, stackplot3d!
public LayerGeometry, stack_geometry

# --- the viewer -------------------------------------------------------------------------
export chipviewer

end
