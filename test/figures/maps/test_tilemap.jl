# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using CalvanaEngine.Geometry: AARect, AARegion
include(joinpath(@__DIR__, "..", "..", "run_fixture.jl"))

const MAP_LAYERS = [
    (name=:DIE, bottom=0.0, thickness=0.1, fixed=false),
    (name=:AMBIENT, bottom=0.1, thickness=1.0, fixed=true),
]
# Three die Tiles, two under /SoC/GPU and one under /SoC/CPU, and the air above them.
const MAP_STACK = stack_geometry(
    [
        AARegion(AARect(0, 0, 1, 1)),
        AARegion(AARect(1, 0, 2, 1)),
        AARegion(AARect(2, 0, 4, 1)),
        AARegion(AARect(0, 0, 4, 1)),
    ],
    [1, 1, 1, 2],
    MAP_LAYERS;
    leaves=["/SoC/GPU/SM0", "/SoC/GPU/SM1", "/SoC/CPU", nothing],
)

@testset "a map of values spans the quantity's range, with a colour bar" begin
    figure, axis, plot = tilemap(
        MAP_STACK, :DIE; color=[318.15, 338.15, 358.15], quantity=CalvanaPlots.TEMPERATURE
    )
    @test plot.tile_colorrange[] == (0.0, 120.0)
    @test plot.tile_colormap[] === :turbo
    @test Makie.to_value(plot.tile_values)[1:3] ≈ [45.0, 65.0, 85.0]
    @test only(filter(b -> b isa Makie.Colorbar, figure.content)).label[] ==
        "Temperature (°C)"
    @testset "one value per state leaves the air with none" begin
        plot = tilemap(MAP_STACK, :AMBIENT; color=[1.0, 2.0, 3.0]).plot
        @test isnan(Makie.to_value(plot.tile_values)[4])
    end
end

@testset "a map of categories takes the group colours sorted by name, with a legend" begin
    figure, axis, plot = tilemap(
        MAP_STACK, :DIE; color=[:VDD_GPU, :VDD_GPU, :VDD_CPU, nothing]
    )
    colors = CalvanaPlots._group_colors()
    vertex = Makie.to_value(plot.vertex_colors)
    @test vertex[1] == colors[2] && vertex[9] == colors[1]  # VDD_CPU sorts first
    legend = only(filter(b -> b isa Makie.Legend, figure.content))
    @test [entry.label[] for entry in legend.entrygroups[][1][2]] == ["VDD_CPU", "VDD_GPU"]
    @testset "an order given wins" begin
        plot =
            tilemap(MAP_STACK, :DIE; color=[:A, :A, :B, nothing], categories=[:B, :A]).plot
        @test Makie.to_value(plot.vertex_colors)[1] == colors[2]
    end
    @testset "categories not one per Tile are refused" begin
        @test_throws DimensionMismatch tilemap(MAP_STACK, :DIE; color=[:A, :B])
    end
end

@testset "with no groups, the blocks of the first level that parts the Layer are named" begin
    plot = tilemap(MAP_STACK, :DIE).plot
    @test plot.name_texts[] == ["GPU", "CPU"]
    @testset "groups given replace them" begin
        plot = tilemap(MAP_STACK, :DIE; groups=[1, 1, 1, 0], group_names=["chip"]).plot
        @test plot.name_texts[] == ["chip"]
    end
end

@testset "a Layer the chip does not have is refused, naming its Layers" begin
    @test_throws "its Layers are :DIE, :AMBIENT" tilemap(MAP_STACK, :SINK)
end

@testset "from a chip, lengths in mm, and selections as groups" begin
    (; run, catalog, chip) = small_run()
    figure, axis, plot = tilemap(chip, catalog, :DIE)
    @test (axis.xlabel[], axis.ylabel[]) == ("x (mm)", "y (mm)")
    plot = tilemap(chip, catalog, :DIE; groups=["/CORE"]).plot
    @test plot.name_texts[] == ["/CORE"]
end

@testset "from a run, the quantity at the moment said" begin
    (; run, catalog, chip) = small_run()
    peak = tilemap(run, chip, :DIE; moment=:peak).plot
    last_step = tilemap(run, chip, :DIE; moment=:last).plot
    @test all(
        Makie.to_value(peak.tile_values)[1:4] .>= Makie.to_value(last_step.tile_values)[1:4]
    )
    power = tilemap(run, chip, :DIE; moment=:average, quantity=CalvanaPlots.POWER).plot
    @test power.tile_colormap[] === :viridis
    @testset "a moment not among those named is refused" begin
        @test_throws "moment is :hottest" tilemap(run, chip, :DIE; moment=:hottest)
    end
    @testset "a quantity a map does not read from a run is refused" begin
        @test_throws "a map reads" tilemap(
            run, chip, :DIE; moment=:peak, quantity=CalvanaPlots.MARGIN
        )
    end
    @testset "a chip the run was not built on is refused" begin
        other = compile_chip(RUN_DESCRIPTION, RUN_FLOORPLAN).chip
        @test_throws "not the one the run was built on" tilemap(
            run, other, :DIE; moment=:peak
        )
    end
end
