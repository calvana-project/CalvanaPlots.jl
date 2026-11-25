# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using CalvanaEngine.Geometry: AARect, AARegion

const VIEWER_STACK = stack_geometry(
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

@testset "grouping by path level" begin
    @test CalvanaPlots._deepest_level(VIEWER_STACK) == 3
    @test CalvanaPlots._level_groups(VIEWER_STACK, 1) ==
        (groups=[1, 1, 1, 0], names=["/GPU"])
    @test CalvanaPlots._level_groups(VIEWER_STACK, 2) ==
        (groups=[1, 1, 2, 0], names=["/GPU/SM0", "/GPU/IO"])
    @testset "a Leaf above the level is in no group" begin
        @test CalvanaPlots._level_groups(VIEWER_STACK, 3).groups == [1, 2, 0, 0]
    end
end

@testset "what a click selects" begin
    @testset "with groups, the whole group, which becomes the centre" begin
        @test CalvanaPlots._select([1, 1, 2, 0], 2) == (selection=[1, 2], centre=1)
    end
    @testset "with no groups, the Tile, which becomes the centre" begin
        @test CalvanaPlots._select(nothing, 3) == (selection=[3], centre=3)
    end
    @testset "a Tile in no group alone, around the chip's centre" begin
        @test CalvanaPlots._select([1, 1, 2, 0], 4) == (selection=[4], centre=nothing)
    end
    @testset "nothing clears" begin
        @test CalvanaPlots._select([1, 1, 2, 0], nothing) ==
            (selection=Int[], centre=nothing)
    end
end

@testset "the inset slider gives the small insets most of its travel" begin
    @test CalvanaPlots._inset_fraction(0.5) == 0.25
    @test CalvanaPlots._inset_fraction(1) == 1.0
end

@testset "the floor grid" begin
    @test CalvanaPlots._nice_step(48, 10) == 5.0
    @test CalvanaPlots._nice_step(0.9, 10) ≈ 0.1
    lines = CalvanaPlots._floor_grid(VIEWER_STACK, -1.0)
    @test all(line -> line[1][3] == line[2][3] == -1.0, lines)
    xs = [line[1][1] for line in lines if line[1][1] == line[2][1]]
    @test minimum(xs) < -1 && maximum(xs) > 3  # under the whole stack, with a margin
    @test isempty(CalvanaPlots._floor_grid(LayerGeometry[], 0.0))
end

@testset "the floor grid's margin is a fifth of the larger side" begin
    lines = CalvanaPlots._floor_grid(VIEWER_STACK, 0.0)
    xs = [line[1][1] for line in lines if line[1][1] == line[2][1]]
    @test minimum(xs) <= -1 - 4 / 5  # the stack spans x from -1 to 3, its larger side 4
end
