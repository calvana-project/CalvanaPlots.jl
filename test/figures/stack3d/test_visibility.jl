# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

@testset "the Tiles drawn" begin
    @test CalvanaPlots._drawn_tiles(STACK_WITH_BOUNDARY, false, Symbol[]) == [1, 2]
    @test CalvanaPlots._drawn_tiles(STACK_WITH_BOUNDARY, true, Symbol[]) == [1, 2, 3]
    @test CalvanaPlots._drawn_tiles(STACK_WITH_BOUNDARY, true, [:DIE]) == [3]
end
