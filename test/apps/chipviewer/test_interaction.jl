# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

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
