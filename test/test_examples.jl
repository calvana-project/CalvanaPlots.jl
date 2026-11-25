# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The examples run in a window, which a test cannot open; what they build is checked here, so
# that an example breaks a test rather than a reader's first run.

using CalvanaEngine: compile_chip, load_config, load_floorplan
using CalvanaEngine.Catalog: leafpath
using CalvanaEngine.Compile: nstates, ntiles

include(joinpath(@__DIR__, "..", "examples", "gpu_stack", "metrics.jl"))

@testset "the gpu_stack example" begin
    folder = joinpath(@__DIR__, "..", "examples", "gpu_stack")
    (; chip, catalog) = compile_chip(
        load_config(joinpath(folder, "chip.yaml")),
        load_floorplan(joinpath(folder, "floorplan.yaml")),
    )
    metrics = gpu_stack_metrics(chip, catalog)

    @testset "compiles to a die of some hundreds of Tiles under its spreader and sink" begin
        @test [layer.name for layer in stack_geometry(chip, catalog)] == [:DIE, :SPREADER, :SINK, :AMBIENT]
        @test ntiles(chip) > 500
    end
    @testset "power only where a Leaf draws it, none elsewhere" begin
        has_leaf = [leafpath(catalog, tile) !== nothing for tile in 1:ntiles(chip)]
        @test all(isfinite, metrics.power[has_leaf])
        @test all(isnan, metrics.power[.!has_leaf])
    end
    @testset "opens in the viewer" begin
        (; plot) = chipviewer(chip, catalog; metrics)
        @test length(meshes(plot)) == 4
    end
end
