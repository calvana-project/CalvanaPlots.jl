# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# What every test file shares: the names it imports and the helpers it calls. `runtests.jl`
# loads this file into each test file's module before the file runs, and each file runs in a
# module of its own, so nothing one test file defines reaches another.

using CalvanaPlots
using CalvanaPlots: LayerGeometry, stack_geometry
using Makie: Makie

"""
    meshes(plot)

Return the meshes among `plot`'s children: one for each *Layer* drawn, in *Layer* order.
"""
meshes(plot) = filter(child -> child isa Makie.Mesh, plot.plots)
