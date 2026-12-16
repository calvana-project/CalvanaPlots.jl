# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

include(joinpath(@__DIR__, "..", "..", "run_fixture.jl"))

using CalvanaEngine.Vocabulary: VoltageDomain

const GROUPS_CATALOG = small_run().catalog

@testset "each item of a selection is a group, named by it" begin
    @test CalvanaPlots._tile_groups(GROUPS_CATALOG, 5) ==
        (tiles=[5], groups=[1], names=["AMBIENT (Tile 5)"])  # the ambient has no Leaf
    @test CalvanaPlots._tile_groups(GROUPS_CATALOG, [3, 1]) == (
        tiles=[3, 1],
        groups=[1, 2],
        names=["/CORE on DIE (Tile 3)", "/CORE on DIE (Tile 1)"],
    )
    @test CalvanaPlots._tile_groups(GROUPS_CATALOG, "/CORE") ==
        (tiles=[1, 2, 3, 4], groups=[1, 1, 1, 1], names=["/CORE"])
    @testset "a domain is named by its name alone" begin
        @test CalvanaPlots._tile_groups(GROUPS_CATALOG, VoltageDomain(:VDD)).names ==
            ["VDD"]
    end
    @testset "a Tile named twice is listed in each group" begin
        @test CalvanaPlots._tile_groups(GROUPS_CATALOG, [1, "/CORE"]).tiles ==
            [1, 1, 2, 3, 4]
    end
end

@testset "without a catalog, only Tile numbers name Tiles" begin
    @test CalvanaPlots._tile_groups(nothing, [2, 4]).tiles == [2, 4]
    @test_throws "needs the chip's catalog" CalvanaPlots._tile_groups(nothing, "/CORE")
end

@testset "an empty selection is refused" begin
    @test_throws "the selection is empty" CalvanaPlots._tile_groups(GROUPS_CATALOG, Int[])
end
