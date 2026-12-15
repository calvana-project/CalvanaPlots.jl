# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using CalvanaEngine: compile_chip, parse_config, parse_floorplan
using CalvanaEngine.Catalog: tiles
using CalvanaEngine.Geometry: AARect, AARegion, shapes

const DIE_AND_AIR = [
    (name=:DIE, bottom=0.0, thickness=0.7, fixed=false),
    (name=:AMBIENT, bottom=0.7, thickness=1.0, fixed=true),
]

@testset "stack_geometry from plain vectors" begin
    l_shape = AARegion([AARect(0, 0, 2, 1), AARect(0, 1, 1, 2)])
    square = AARegion(AARect(3, 0, 5, 2))  # x in 2..3 is a gap in the floorplan
    air = AARegion(AARect(0, 0, 5, 2))
    die, ambient = stack_geometry([l_shape, square, air], [1, 1, 2], DIE_AND_AIR)

    @testset "each Layer keeps its own numbers" begin
        @test (die.name, die.bottom, die.thickness, die.fixed) == (:DIE, 0.0, 0.7, false)
        @test (ambient.name, ambient.bottom, ambient.thickness, ambient.fixed) ==
            (:AMBIENT, 0.7, 1.0, true)
    end
    @testset "a Tile of several rectangles appears once for each" begin
        @test die.tiles == [1, 1, 2]
        @test die.rects == [shapes(l_shape); shapes(square)]
    end
    @testset "a gap in the floorplan stays empty" begin
        @test all(rect -> rect.east <= 2 || rect.west >= 3, die.rects)
    end
    @testset "a Layer with no Tiles is kept, empty" begin
        three = [DIE_AND_AIR; (name=:EMPTY, bottom=1.7, thickness=1.0, fixed=false)]
        empty_layer = last(stack_geometry([square], [1], three))
        @test empty_layer.name == :EMPTY
        @test isempty(empty_layer.rects) && isempty(empty_layer.tiles)
    end
    @testset "refuses a code that is no Layer, naming the Tile" begin
        @test_throws "Tile 2 has Layer code 3" stack_geometry(
            [square, air], [1, 3], DIE_AND_AIR
        )
        @test_throws ArgumentError stack_geometry([square], [0], DIE_AND_AIR)
    end
    @testset "each rectangle carries its Tile's Leaf, if any" begin
        with_leaves = stack_geometry(
            [l_shape, square, air], [1, 1, 2], DIE_AND_AIR; leaves=["/A", "/B", nothing]
        )
        @test first(with_leaves).leaves == ["/A", "/A", "/B"]
        @test last(with_leaves).leaves == [nothing]
        @test all(isnothing, die.leaves)
        @test_throws "expected one path, or nothing, for each Tile" stack_geometry(
            [square, air], [1, 2], DIE_AND_AIR; leaves=["/A"]
        )
    end
    @testset "refuses regions and codes of different lengths" begin
        @test_throws DimensionMismatch stack_geometry([square, air], [1], DIE_AND_AIR)
    end
end

@testset "stack_geometry from a compiled chip" begin
    description = parse_config("""
        vocabulary: {voltage_domains: [VDD], clock_domains: [CLK], power_models: [default]}
        materials:
          silicon: {conductivity: 150, density: 2330, specific_heat: 700}
          copper: {conductivity: 400, density: 8960, specific_heat: 385}
          air: {conductivity: 1000, density: .inf, specific_heat: .inf}
        stack:
          - {layer: DIE, material: silicon, thickness: 0.7, datum: true}
          - {layer: SINK, material: copper, thickness: 5, on: DIE}
          - {layer: AMBIENT, material: air, thickness: 1, on: SINK}
        voltage_domains: {VDD: "**"}
        clock_domains: {CLK: "**"}
        power_models: {default: "**"}
        tree:
          - socket: S0
            contains: [{block: CORE_0}, {block: CORE_1}]
        """)
    floorplan = parse_floorplan("""
        floorplan:
          - {layer: AMBIENT, extent: [0, 0, 20, 10]}
          - {layer: SINK, extent: [0, 0, 20, 10], subdivision: grid_2x2}
          - layer: DIE
            extent: [0, 0, 20, 10]
            contains:
              - {path: /S0/CORE_0, footprint: [1, 1, 5, 7]}
              - {path: /S0/CORE_1, footprint: [6, 1, 10, 7]}
        """)
    (; chip, catalog) = compile_chip(description, floorplan)
    stack = stack_geometry(chip, catalog)

    @test [layer.name for layer in stack] == [:DIE, :SINK, :AMBIENT]
    @test [layer.bottom for layer in stack] ≈ [0.0, 0.7, 5.7]
    @test [layer.thickness for layer in stack] == [0.7, 5.0, 1.0]
    @test [layer.fixed for layer in stack] == [false, false, true]
    @testset "stackplot3d draws a compiled chip, one mesh per Layer" begin
        compiled_plot = stackplot3d(chip, catalog).plot
        @test length(meshes(compiled_plot)) == length(stack)
    end
    @testset "each Tile carries its Leaf's path, from the catalog" begin
        @test first(stack).leaves == ["/S0/CORE_0", "/S0/CORE_1"]
        @test all(isnothing, stack[2].leaves)
    end
    @testset "each Layer holds the Tiles the catalog gives it" begin
        for layer in stack
            @test unique(layer.tiles) == tiles(catalog, layer.name)
        end
    end
end

@testset "stack_geometry places each Layer at its Elevation from the Datum" begin
    description = parse_config("""
        vocabulary: {voltage_domains: [VDD], clock_domains: [CLK], power_models: [default]}
        materials:
          silicon: {conductivity: 150, density: 2330, specific_heat: 700}
          copper: {conductivity: 400, density: 8960, specific_heat: 385}
          air: {conductivity: 1000, density: .inf, specific_heat: .inf}
        stack:
          - {layer: BOARD, material: copper, thickness: 2, below: BASE}
          - {layer: BASE, material: silicon, thickness: 0.5, datum: true}
          - {layer: LEFT, material: silicon, thickness: 0.2, on: BASE}
          - {layer: RIGHT, material: silicon, thickness: 0.2, on: BASE}
          - {layer: AMBIENT, material: air, thickness: 1, on: LEFT}
        voltage_domains: {VDD: "**"}
        clock_domains: {CLK: "**"}
        power_models: {default: "**"}
        tree:
          - socket: S0
            contains: [{block: CORE_0}, {block: CORE_1}]
        """)
    floorplan = parse_floorplan("""
        floorplan:
          - {layer: AMBIENT, extent: [0, 0, 20, 10]}
          - {layer: BOARD, extent: [0, 0, 20, 10]}
          - {layer: BASE, extent: [0, 0, 20, 10]}
          - layer: LEFT
            extent: [0, 0, 10, 10]
            contains: [{path: /S0/CORE_0, footprint: [1, 1, 5, 7]}]
          - layer: RIGHT
            extent: [10, 0, 20, 10]
            contains: [{path: /S0/CORE_1, footprint: [11, 1, 15, 7]}]
        """)
    (; chip, catalog) = compile_chip(description, floorplan)
    stack = stack_geometry(chip, catalog)
    bottom = Dict(layer.name => layer.bottom for layer in stack)

    @test [layer.name for layer in stack] == [:BOARD, :BASE, :LEFT, :RIGHT, :AMBIENT]
    @testset "a Layer below the Datum is not measured from the lowest Layer" begin
        @test bottom[:BOARD] ≈ -2.0
        @test bottom[:BASE] == 0.0
    end
    @testset "two Layers side by side are not stacked one above the other" begin
        @test bottom[:LEFT] ≈ 0.5
        @test bottom[:RIGHT] ≈ 0.5
        drawn = CalvanaPlots._drawn_levels(stack, 0, 0)
        @test drawn[3].bottom ≈ drawn[4].bottom
    end
end

@testset "stack_geometry refuses longer codes and leaves, not only shorter" begin
    square = AARegion(AARect(0, 0, 1, 1))
    @test_throws DimensionMismatch stack_geometry([square], [1, 2], DIE_AND_AIR)
    @test_throws DimensionMismatch stack_geometry(
        [square, square], [1, 2], DIE_AND_AIR; leaves=["/A", "/B", "/C"]
    )
end
