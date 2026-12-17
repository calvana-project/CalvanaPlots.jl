# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

include(joinpath(@__DIR__, "..", "..", "run_fixture.jl"))

@testset "states cut into intervals where a lane's state changes" begin
    intervals = CalvanaPlots._state_intervals(0.0:5.0, [:a :a :b :b :a; :x :x :x :x :x])
    @test intervals.lane == [1, 1, 1, 2]
    @test intervals.start == [0, 2, 4, 0] && intervals.stop == [2, 4, 5, 5]
    @test intervals.category == [:a, :b, :a, :x]
    @testset "nothing and missing leave gaps, and the categories keep their type" begin
        gaps = CalvanaPlots._state_intervals(
            0:4, Union{Nothing,Missing,Symbol}[nothing :over missing :over]
        )
        @test gaps.start == [1.0, 3.0] && gaps.stop == [2.0, 4.0]
        @test eltype(gaps.category) == Symbol
    end
    @test_throws DimensionMismatch CalvanaPlots._state_intervals(0:2, [:a :b :c])
    @test CalvanaPlots._state_intervals(0:4, [:a :a :a :a; :x :y :y :y]).lane == [1, 2, 2]
end

@testset "each group's excursions over its limit, and the totals a sign-off quotes" begin
    edges = 0:6
    lines = [80.0 96 91 96 80 80; 50 50 50 50 50 50]
    found = CalvanaPlots._limit_lanes(
        edges, lines, [95.0, 90.0], [3.0, 3.0], [10.0, 10.0], :higher
    )
    @test found.intervals.lane == [1, 1]
    @test found.intervals.start == [1.0, 3.0] && found.intervals.stop == [2.0, 4.0]
    @test found.intervals.category == [:over, :over]
    @test found.totals.count == [2, 0]
    @test found.totals.time_over == [2.0, 0.0]
    @test isequal(found.totals.rise, [1.0, NaN])
    @testset "each line its own limit, gate and band" begin
        lanes = CalvanaPlots._limit_lanes(
            0:3, [80.0 96 80; 80 96 80], [95.0, 100.0], [3.0, 3.0], [10.0, 10.0], :higher
        )
        @test lanes.totals.count == [1, 0]
        gated = CalvanaPlots._limit_lanes(
            0:5,
            [80.0 96 91 96 80; 80 96 91 96 80],
            [95.0, 95.0],
            [3.0, 20.0],
            [10.0, 10.0],
            :higher,
        )
        @test gated.totals.count == [2, 1]
        banded = CalvanaPlots._limit_lanes(
            0:3, [80.0 92 96; 80 92 96], [95.0, 95.0], [3.0, 3.0], [10.0, 2.0], :higher
        )
        @test banded.totals.rise == [2.0, 1.0]
    end
    @testset "the fastest rise of a line's excursions" begin
        found = CalvanaPlots._limit_lanes(
            0:7, [80.0 96 80 84 93 96 80], [95.0], [3.0], [10.0], :higher
        )
        @test found.totals.rise == [1.0]
    end
    @testset "the conventions reach the count" begin
        strict_off = CalvanaPlots._limit_lanes(
            0:3, [80.0 95 80], [95.0], [3.0], [10.0], :higher; strict=false
        )
        @test strict_off.totals.count == [1]
    end
end

@testset "a value behind the lanes reduced to the columns, the worst of each" begin
    reduced = CalvanaPlots._column_worst(0:6, [1.0 5 2 3 9 4], 3, :higher)
    @test reduced.edges == [0.0, 2.0, 4.0, 6.0] && reduced.values == [5.0 3.0 9.0]
    @test CalvanaPlots._column_worst(0:6, [1.0 5 2 3 9 4], 3, :lower).values ==
        [1.0 2.0 4.0]
    @test isequal(
        CalvanaPlots._column_worst(0:4, [NaN NaN 1.0 2.0], 2, :higher).values, [NaN 2.0]
    )
    @test CalvanaPlots._column_worst(0:2, [1.0 2.0], 5, :higher).values == [1.0 2.0]
    # Kept as they are, a value that is not finite was drawn at an end of the range.
    @test isequal(CalvanaPlots._column_worst(0:2, [Inf 2.0], 5, :higher).values, [NaN 2.0])
    @test isequal(
        CalvanaPlots._column_worst(0:4, [3.0 NaN 2.0 NaN], 2, :higher).values, [3.0 2.0]
    )
    @test CalvanaPlots._column_worst([0.0, 1, 2, 10], [1.0 2 3], 3, :higher).edges ==
        [0.0, 1, 2, 10]
    @testset "a Step longer than a column reaches every column it overlaps" begin
        long = CalvanaPlots._column_worst(
            [0.0, 1.0, 2.0, 1000.0], [5.0 6.0 11.0], 2, :higher
        )
        @test long.values == [11.0 11.0]  # the second column too, not NaN
    end
end

@testset "a run's lines, its start left out, in the unit shown" begin
    (; run) = two_node_run()
    lines = CalvanaPlots._run_lane_lines(run, nothing, CalvanaPlots.TEMPERATURE, nothing)
    @test lines.names == ["CORE", "CACHE"]
    @test length(lines.edges) == size(lines.values, 2) + 1
    @test first(lines.edges) == 0.0
    @test all(value -> 40 < value < 50, lines.values)  # °C, not K
    power = CalvanaPlots._run_lane_lines(run, nothing, CalvanaPlots.POWER, nothing)
    @test power.edges == lines.edges  # a power's Steps are the same Steps
end
