# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using CalvanaEngine.Geometry: AARect, AARegion

# Two die Tiles (states) and one Tile of ambient air (a Boundary Tile), numbered as compile
# does.
const COLOR_STACK = stack_geometry(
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

@testset "counting Tiles and states" begin
    @test CalvanaPlots._tile_counts(COLOR_STACK) == (ntiles=3, nstates=2)
end

@testset "the Tiles drawn" begin
    @test CalvanaPlots._drawn_tiles(COLOR_STACK, false, Symbol[]) == [1, 2]
    @test CalvanaPlots._drawn_tiles(COLOR_STACK, true, Symbol[]) == [1, 2, 3]
    @test CalvanaPlots._drawn_tiles(COLOR_STACK, true, [:DIE]) == [3]
end

@testset "one value per Tile, from a vector per Tile or per state" begin
    counts = CalvanaPlots._tile_counts(COLOR_STACK)
    @test CalvanaPlots._tile_values([60, 90, 25], counts) == [60.0, 90.0, 25.0]
    per_state = CalvanaPlots._tile_values([60.0, 90.0], counts)
    @test per_state[1:2] == [60.0, 90.0] && isnan(per_state[3])
    message = "1 values for a chip of 3 Tiles, 2 of them states"
    @test_throws message CalvanaPlots._tile_values([60.0], counts)
end

@testset "the colour range, in order of precedence" begin
    values = [60.0, 90.0, 25.0]
    range(given, quantity, relative; drawn=[1, 2]) =
        CalvanaPlots._color_range(values, drawn, given, quantity, relative)

    @testset "a range given wins over everything" begin
        @test range((10, 20), :temperature, true) == (10.0, 20.0)
    end
    @testset "a quantity spans its standard range, whatever the values" begin
        @test range(nothing, :temperature, false) == (0.0, 120.0)
    end
    @testset "relative spans the Tiles drawn, and is the default" begin
        @test range(nothing, :temperature, true) == (60.0, 90.0)
        @test range(nothing, nothing, false) == (60.0, 90.0)
        @test range(nothing, nothing, false; drawn=[1, 2, 3]) == (25.0, 90.0)
    end
    @testset "relative skips a NaN, and survives no value or one value" begin
        @test CalvanaPlots._color_range([60.0, NaN], [1, 2], nothing, nothing, false) ==
            (60.0, 61.0)
        @test CalvanaPlots._color_range([NaN], [1], nothing, nothing, false) == (0.0, 1.0)
    end
    @testset "refuses a quantity with no standard range, listing those known" begin
        @test_throws ":power; expected one of :temperature" range(nothing, :power, false)
    end
end

@testset "relative colours skip an infinite value" begin
    @test CalvanaPlots._color_range(
        [60.0, Inf, 90.0], [1, 2, 3], nothing, nothing, false
    ) == (60.0, 90.0)
end
