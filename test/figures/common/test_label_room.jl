# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using CalvanaPlots: _span_with_labels

@testset "no label: the values' span, widened by the margin at each end" begin
    @test all(
        _span_with_labels([0.0, 10.0], Float64[], Float64[], 500, :high) .≈ (-0.5, 10.5)
    )
end

@testset "a label reaching right moves the high end until it fits" begin
    low, high = _span_with_labels([0.0, 10.0], [10.0], [100.0], 500, :high)
    @test low ≈ -0.5
    @test 10.0 + 100 * (high - low) / 500 ≈ high  # the label ends at the edge
end

@testset "a label reaching down moves the low end until it fits" begin
    low, high = _span_with_labels([0.0, 10.0], [0.0], [50.0], 400, :low)
    @test high ≈ 10.5
    @test 0.0 - 50 * (high - low) / 400 ≈ low
end

@testset "a label already inside the span moves nothing" begin
    @test all(_span_with_labels([0.0, 10.0], [1.0], [10.0], 500, :high) .≈ (-0.5, 10.5))
end

@testset "a label as wide as the axis is left to the edge" begin
    @test all(_span_with_labels([0.0, 10.0], [10.0], [500.0], 500, :high) .≈ (-0.5, 10.5))
end

@testset "one value, or none, still gives a span" begin
    low, high = _span_with_labels([5.0], Float64[], Float64[], 500, :high)
    @test low < 5.0 < high
    @test _span_with_labels([NaN], Float64[], Float64[], 500, :high) == (0.0, 1.0)
end
