# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using CalvanaPlots: _crossings

@testset "a crossing is estimated by a straight line between the runs around it" begin
    @test _crossings([1.0, 2.0], [104.0, 91.0], 95.0) ≈ [1 + 9 / 13]
    @test _crossings([1.0, 2.0], [91.0, 104.0], 95.0) ≈ [1 + 4 / 13]  # rising
end

@testset "the runs are followed in order of setting, not as given" begin
    @test _crossings([2.0, 1.0], [91.0, 104.0], 95.0) ≈ [1 + 9 / 13]
    @test _crossings([1.0, 3.0, 2.0], [90.0, 90.0, 100.0], 95.0) ≈ [1.5, 2.5]
end

@testset "a line that crosses back is marked at each crossing" begin
    @test _crossings([1.0, 2.0, 3.0], [90.0, 100.0, 90.0], 95.0) ≈ [1.5, 2.5]
end

@testset "a run exactly on the limit is one crossing at its setting" begin
    @test _crossings([1.0, 2.0, 3.0], [90.0, 95.0, 100.0], 95.0) == [2.0]
    @test _crossings([1.0, 2.0], [95.0, 95.0], 95.0) == [1.0, 2.0]
end

@testset "no crossing: a line on one side, or a limit that is not finite" begin
    @test isempty(_crossings([1.0, 2.0], [80.0, 90.0], 95.0))
    @test isempty(_crossings([1.0, 2.0], [80.0, 100.0], NaN))
end

@testset "a run with no answer or no setting is stepped over" begin
    @test _crossings([1.0, 2.0, 3.0], [90.0, NaN, 100.0], 95.0) ≈ [2.0]
    @test _crossings([1.0, NaN, 3.0], [90.0, 200.0, 100.0], 95.0) ≈ [2.0]
    @test _crossings([1.0, NaN, 3.0], [90.0, 80.0, 100.0], 95.0) ≈ [2.0]
end

@testset "two runs a hair either side of the limit still cross" begin
    # The sign of the product of the two distances rounded to zero, and lost the crossing.
    @test _crossings([1.0, 2.0], [-1e-200, 1e-200], 0.0) ≈ [1.5]
end
