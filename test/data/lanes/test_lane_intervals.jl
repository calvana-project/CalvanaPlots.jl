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
end

@testset "intervals thinner than a pixel column merged, the others kept exactly" begin
    flicker = CalvanaPlots._state_intervals(
        0:1000, reshape([isodd(step) ? :a : :b for step in 1:1000], 1, :)
    )
    merged = CalvanaPlots._merge_intervals(flicker, (0, 1000), 10)
    @testset "a tie goes to the category that came first, neighbours joined" begin
        @test merged == (; lane=[1], start=[0.0], stop=[1000.0], category=[:a])
    end
    @testset "a lane changing at most once a column is kept as it is" begin
        sparse = CalvanaPlots._state_intervals(
            0:10, reshape([fill(:a, 3); fill(:b, 7)], 1, :)
        )
        @test CalvanaPlots._merge_intervals(sparse, (0, 10), 5) == sparse
    end
    @testset "the category holding a crowded column longest takes it" begin
        mostly_b = CalvanaPlots._state_intervals(
            0:10, reshape([:a, :b, :b, :b, :a, :b, :b, :b, :b, :b], 1, :)
        )
        @test CalvanaPlots._merge_intervals(mostly_b, (0, 10), 1).category == [:b]
    end
    @testset "a gap holding most of a column leaves it empty" begin
        brief = CalvanaPlots._state_intervals(
            0:10,
            reshape(
                Union{Nothing,Symbol}[step in (3, 6) ? :a : nothing for step in 1:10], 1, :,
            ),
        )
        @test isempty(CalvanaPlots._merge_intervals(brief, (0, 10), 1).lane)
        @testset "unless it is the category preferred" begin
            kept = CalvanaPlots._merge_intervals(brief, (0, 10), 1; prefer=:a)
            @test kept == (; lane=[1], start=[0.0], stop=[10.0], category=[:a])
        end
    end
end

@testset "a line over its limit at each Step" begin
    values = [90.0 96.0 94.0; 50.0 60.0 70.0]
    states = CalvanaPlots._over_states(values, [95.0, NaN], :higher)
    @test isequal(states, [nothing :over nothing; nothing nothing nothing])
    @test isequal(
        CalvanaPlots._over_states([3.0 1.0], [2.0], :lower),
        Union{Nothing,Symbol}[nothing :over],
    )
end

@testset "what a sign-off quotes of a line against its limit" begin
    line = [80, 90, 96, 97, 80, 96]
    totals = CalvanaPlots._limit_totals(0:6, line, 95, 10, :higher)
    @test totals == (; count=2, time_over=3.0, rise=1.0)
    @testset "a crossing that never stood the band inside its limit is no rise" begin
        @test isnan(CalvanaPlots._limit_totals(0:3, [90, 96, 97], 95, 10, :higher).rise)
    end
    @testset "a quantity worse lower crosses downwards" begin
        @test CalvanaPlots._limit_totals(0:3, [20, 12, 4], 5, 10, :lower) ==
            (; count=1, time_over=1.0, rise=2.0)
    end
    @test CalvanaPlots._limit_totals(0:2, [1, 2], 95, 10, :higher).count == 0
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
