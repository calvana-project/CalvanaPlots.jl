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
