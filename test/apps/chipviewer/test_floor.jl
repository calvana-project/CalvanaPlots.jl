# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

@testset "the floor grid" begin
    @test CalvanaPlots._nice_step(48, 10) == 5.0
    @test CalvanaPlots._nice_step(0.9, 10) ≈ 0.1
    lines = CalvanaPlots._floor_grid(STACK_WITH_LEAVES, -1.0)
    @test all(line -> line[1][3] == line[2][3] == -1.0, lines)
    xs = [line[1][1] for line in lines if line[1][1] == line[2][1]]
    @test minimum(xs) < -1 && maximum(xs) > 3  # under the whole stack, with a margin
    @test isempty(CalvanaPlots._floor_grid(LayerGeometry[], 0.0))
end

@testset "the floor grid's margin is a fifth of the larger side" begin
    lines = CalvanaPlots._floor_grid(STACK_WITH_LEAVES, 0.0)
    xs = [line[1][1] for line in lines if line[1][1] == line[2][1]]
    @test minimum(xs) <= -1 - 4 / 5  # the stack spans x from -1 to 3, its larger side 4
end
