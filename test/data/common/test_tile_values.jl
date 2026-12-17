# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

@testset "counting Tiles and states" begin
    @test CalvanaPlots._tile_counts(STACK_WITH_BOUNDARY) == (ntiles=3, nstates=2)
end

@testset "one value per Tile, from a vector per Tile or per state" begin
    counts = CalvanaPlots._tile_counts(STACK_WITH_BOUNDARY)
    @test CalvanaPlots._tile_values([60, 90, 25], counts) == [60.0, 90.0, 25.0]
    per_state = CalvanaPlots._tile_values([60.0, 90.0], counts)
    @test per_state[1:2] == [60.0, 90.0] && isnan(per_state[3])
    message = "1 values for a chip of 3 Tiles, 2 of them states"
    @test_throws message CalvanaPlots._tile_values([60.0], counts)
end

@testset "a value that is not finite is no value" begin
    counts = CalvanaPlots._tile_counts(STACK_WITH_BOUNDARY)
    # An infinite value was kept, and coloured at the end of the range.
    @test isequal(CalvanaPlots._tile_values([60.0, Inf, -Inf], counts), [60.0, NaN, NaN])
    @test isequal(CalvanaPlots._tile_values([Inf, 90.0], counts), [NaN, 90.0, NaN])
end
