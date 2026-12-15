# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using CalvanaPlots: _beats, _better, _front_steps, _over_limit, _pareto_front

const SPEEDS = [1.00, 1.10, 1.22, 1.05, 1.15, 1.30]
const PEAKS = [78.0, 83.0, 91.0, 85.0, 80.0, 99.0]

@testset "which way is better follows the quantity, else the default" begin
    @test _better(CalvanaPlots.TEMPERATURE, :higher) === :lower
    @test _better(CalvanaPlots.MARGIN, :lower) === :higher
    @test _better(nothing, :higher) === :higher
    plain = CalvanaPlots.Quantity(:speed, "Speed", "", 1.0, 0.0)  # no way worse
    @test _better(plain, :higher) === :higher
end

@testset "a run beats another at least as good on both and better on one" begin
    @test _beats(SPEEDS, PEAKS, 5, 2, :higher, :lower)  # faster and cooler
    @test !_beats(SPEEDS, PEAKS, 1, 5, :higher, :lower)  # cooler but slower
    @test !_beats([1.0, 1.0], [80.0, 80.0], 1, 2, :higher, :lower)  # the same run twice
    @test _beats([1.0, 1.0], [79.0, 80.0], 1, 2, :higher, :lower)  # same gain, cooler
end

@testset "the front: the runs none beats, in order of gain" begin
    everyone = trues(length(SPEEDS))
    @test _pareto_front(SPEEDS, PEAKS, everyone, :higher, :lower) == [1, 5, 3, 6]
    @test _pareto_front(
        SPEEDS, PEAKS, [true, true, true, true, true, false], :higher, :lower
    ) == [1, 5, 3]
    # The other way round, the slowest and the hottest are best.
    @test _pareto_front(SPEEDS, PEAKS, everyone, :lower, :higher) == [1, 4, 3, 6]
end

@testset "two runs of the same gain and cost are both on the front" begin
    @test _pareto_front([1.0, 1.0], [80.0, 80.0], trues(2), :higher, :lower) == [1, 2]
end

@testset "a run with a value that is not finite is left out" begin
    @test _pareto_front([1.0, NaN, 2.0], [80.0, 70.0, 90.0], trues(3), :higher, :lower) ==
        [1, 3]
end

@testset "the staircase claims nothing between two runs" begin
    # From (1.0, 78) to (1.15, 80): up at the slower run's speed to the hotter run's
    # temperature, then across. Across first claimed speed at 78 °C, which no run reaches.
    steps = _front_steps(SPEEDS, PEAKS, [1, 5], :higher, :lower)
    @test steps == [(1.0, 78.0), (1.0, 80.0), (1.15, 80.0)]
    # Better lower on both: the corner is at the higher of each, which both runs reach.
    steps = _front_steps([2.0, 1.0], [5.0, 9.0], [2, 1], :lower, :lower)
    @test steps == [(1.0, 9.0), (2.0, 9.0), (2.0, 5.0)]
end

@testset "past the limit is on the side that is worse" begin
    @test _over_limit(99.0, 95, :lower)
    @test !_over_limit(90.0, 95, :lower)
    @test _over_limit(1.0, 2, :higher)
    @test !_over_limit(99.0, nothing, :lower)
    @test !_over_limit(99.0, NaN, :lower)
end
