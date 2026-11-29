# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

@testset "grouping by path level" begin
    @test CalvanaPlots._deepest_level(STACK_WITH_LEAVES) == 3
    @test CalvanaPlots._level_groups(STACK_WITH_LEAVES, 1) ==
        (groups=[1, 1, 1, 0], names=["/GPU"])
    @test CalvanaPlots._level_groups(STACK_WITH_LEAVES, 2) ==
        (groups=[1, 1, 2, 0], names=["/GPU/SM0", "/GPU/IO"])
    @testset "a Leaf above the level is in no group" begin
        @test CalvanaPlots._level_groups(STACK_WITH_LEAVES, 3).groups == [1, 2, 0, 0]
    end
end

@testset "the first level that parts the Tiles in several groups" begin
    # Every Tile with a Leaf is under /GPU; /GPU/SM0 and /GPU/IO part them.
    @test CalvanaPlots._splitting_level(STACK_WITH_LEAVES) == 2
    @testset "a single Leaf is never parted: its deepest level" begin
        one = stack_geometry(
            [AARegion(AARect(0, 0, 1, 1))],
            [1],
            [(name=:DIE, bottom=0.0, thickness=0.1, fixed=false)];
            leaves=["/CORE/ALU"],
        )
        @test CalvanaPlots._splitting_level(one) == 2
    end
end

@testset "the groupings work from Leaf paths alone, as a run's catalog gives them" begin
    leaves = ["/SoC/GPU/SM0", "/SoC/GPU/SM1", "/SoC/CPU", nothing]
    @test CalvanaPlots._splitting_level(leaves) == 2
    @test CalvanaPlots._level_groups(leaves, 2) ==
        (groups=[1, 1, 2, 0], names=["/SoC/GPU", "/SoC/CPU"])
    @test CalvanaPlots._tile_leaves(STACK_WITH_LEAVES) ==
        ["/GPU/SM0/A", "/GPU/SM0/B", "/GPU/IO", nothing]
end
