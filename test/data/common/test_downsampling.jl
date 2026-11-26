# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

@testset "a short series is kept whole" begin
    @test CalvanaPlots._m4_indices(1:8, [3.0, 1, 4, 1, 5, 9, 2, 6], 2) == 1:8
    @test CalvanaPlots._m4_indices(Float64[], Float64[], 2) == Int[]
end

@testset "a long series keeps each slice's first, last, smallest and largest point" begin
    x = 1:1000
    y = zeros(1000)
    y[437] = 5.0   # a peak one point wide
    y[613] = -3.0  # a dip one point wide
    kept = CalvanaPlots._m4_indices(x, y, 10)
    @test issorted(kept) && allunique(kept)
    @test 437 in kept && 613 in kept
    @test first(kept) == 1 && last(kept) == 1000
    @test length(kept) <= 4 * 10
    @testset "each slice's ends, so that the line joins across slices" begin
        @test all(i in kept for i in (100, 101, 500, 501))
    end
end

@testset "a gap in a long series stays a gap, at the slice's first NaN" begin
    y = ones(1000)
    y[[250, 260]] .= NaN
    kept = CalvanaPlots._m4_indices(1:1000, y, 10)
    @test 250 in kept && !(260 in kept)
end

@testset "a series spanning no time is kept whole" begin
    @test CalvanaPlots._m4_indices(fill(1.0, 100), collect(1.0:100.0), 2) == 1:100
end
