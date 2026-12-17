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

@testset "a value that is not finite is a gap too, kept as a NaN is" begin
    y = ones(1000)
    y[[250, 260]] .= Inf
    kept = CalvanaPlots._m4_indices(1:1000, y, 10)
    @test 250 in kept && !(260 in kept)
    lines = CalvanaPlots._series_lines(1:4, [1.0 Inf 3.0 -Inf], [1], 1.0, 10)
    @test isequal(lines.y, [1.0, NaN, 3.0, NaN, NaN])  # was drawn to infinity
    @testset "a slice keeps its finite extremes beside the gap" begin
        # An infinite value taken as the slice's largest lost the finite peak, index 2.
        y = [1.0, 5.0, Inf, 2.0, 1.0, 1.0, 1.0, 1.0]
        @test CalvanaPlots._m4_indices(1:8, y, 1) == [1, 2, 3, 8]
    end
end

@testset "a series spanning no time is kept whole" begin
    @test CalvanaPlots._m4_indices(fill(1.0, 100), collect(1.0:100.0), 2) == 1:100
end

# One lane's intervals, as the columns `_bin_intervals` takes.
function lane_of(starts, stops, categories)
    return (;
        lane=fill(1, length(starts)),
        start=Float64.(starts),
        stop=Float64.(stops),
        category=collect(categories),
    )
end

@testset "intervals at a column's width or wider keep their edges exactly" begin
    sparse = lane_of([0, 3], [3, 10], [:a, :b])
    @test CalvanaPlots._bin_intervals(sparse, (0, 10), 5) == sparse
    @testset "touching intervals of one category stay apart where nothing is reduced" begin
        touching = lane_of([0, 4, 8], [4, 8, 10], [:a, :a, :a])
        @test CalvanaPlots._bin_intervals(touching, (0, 10), 5) == touching
    end
end

@testset "a crowded column shows the category holding it longest" begin
    flicker = lane_of(0:999, 1:1000, [isodd(step) ? :a : :b for step in 1:1000])
    binned = CalvanaPlots._bin_intervals(flicker, (0, 1000), 10)
    @testset "a tie goes to the category that came first, neighbours joined" begin
        @test binned == lane_of([0], [1000], [:a])
    end
    mostly_b = lane_of([0, 1, 4, 5], [1, 4, 5, 10], [:a, :b, :a, :b])
    @test CalvanaPlots._bin_intervals(mostly_b, (0, 10), 1).category == [:b]
    @testset "a gap holding most of a column leaves it empty" begin
        brief = lane_of([2, 5], [3, 6], [:a, :a])
        @test isempty(CalvanaPlots._bin_intervals(brief, (0, 10), 1).lane)
    end
end

@testset "a category given priority shows wherever it holds a column at all" begin
    brief = lane_of([2, 5], [3, 6], [:over, :over])
    @test CalvanaPlots._bin_intervals(brief, (0, 10), 1; priority=(:over,)) ==
        lane_of([0], [10], [:over])
    @testset "a thin interval across a column's edge widens to both columns" begin
        straddling = lane_of([499.5], [500.5], [:over])
        binned = CalvanaPlots._bin_intervals(straddling, (0, 1000), 10; priority=(:over,))
        @test binned == lane_of([400], [600], [:over])
    end
    @testset "the first of the priority present wins" begin
        mixed = lane_of([0, 1, 2], [1, 2, 10], [:low, :high, :none])
        binned = CalvanaPlots._bin_intervals(mixed, (0, 10), 1; priority=(:high, :low))
        @test binned.category == [:high]
    end
end

@testset "lanes are binned apart" begin
    two = (;
        lane=[1, 2, 2], start=[0.0, 0.0, 0.5], stop=[10.0, 0.5, 1.0], category=[:a, :x, :y]
    )
    binned = CalvanaPlots._bin_intervals(two, (0, 10), 10)
    @test binned.lane == [1, 2] && binned.start == [0.0, 0.0] && binned.stop == [10.0, 1.0]
    @test binned.category == [:a, :x]
end

@testset "a tie between categories goes to the first, however the times round" begin
    edges = collect(range(0.0, 1.0; length=10001))
    states = reshape([isodd(step) ? :a : :b for step in 1:10000], 1, :)
    binned = CalvanaPlots._bin_intervals(
        CalvanaPlots._state_intervals(edges, states), (0.0, 1.0), 10
    )
    @test binned.category == [:a] && binned.start == [0.0] && binned.stop == [1.0]
end

@testset "a tie between a gap and a category goes to the one that came first" begin
    @test CalvanaPlots._bin_intervals(lane_of([0], [0.5], [:a]), (0.0, 1.0), 1) ==
        lane_of([0], [1], [:a])
    @test isempty(
        CalvanaPlots._bin_intervals(lane_of([0.5], [1.0], [:a]), (0.0, 1.0), 1).lane
    )
    @test CalvanaPlots._bin_intervals(
        lane_of([0.5, 0.0], [1.0, 0.5], [:b, :a]), (0.0, 1.0), 1
    ).category == [:a]
end

@testset "a reduced column joins its neighbours of the same category" begin
    @test CalvanaPlots._bin_intervals(
        lane_of([0, 0.9, 1.1], [0.9, 1.1, 3.0], [:a, :b, :c]), (0.0, 3.0), 3
    ) == lane_of([0, 1], [1, 3], [:a, :c])
    @test CalvanaPlots._bin_intervals(
        lane_of([0, 5.0], [3.0, 5.6], [:a, :a]), (0.0, 10.0), 10
    ) == lane_of([0, 5], [3, 6], [:a, :a])
    @test CalvanaPlots._bin_intervals(
        lane_of([0, 2.0], [2.0, 2.6], [:a, :b]), (0.0, 10.0), 10
    ) == lane_of([0, 2], [2, 3], [:a, :b])
    @testset "but not across lanes" begin
        two = (; lane=[1, 2], start=[0.0, 2.0], stop=[2.0, 2.6], category=[:a, :a])
        binned = CalvanaPlots._bin_intervals(two, (0.0, 10.0), 10)
        @test binned.lane == [1, 2] &&
            binned.start == [0.0, 2.0] &&
            binned.stop == [2.0, 3.0]
    end
    # Over two columns: 0.6 of the first, against 0.4 of gap; 0.4 of the second, against
    # 0.6.
    @test CalvanaPlots._bin_intervals(lane_of([0.4], [1.4], [:a]), (0.0, 3.0), 3) ==
        lane_of([0], [1], [:a])
end

@testset "a priority's lower rank wins where its higher one is absent" begin
    mixed = lane_of([0, 1], [1, 10], [:low, :none])
    binned = CalvanaPlots._bin_intervals(mixed, (0.0, 10.0), 1; priority=(:high, :low))
    @test binned.category == [:low]
end

@testset "a span of no time is returned as it is" begin
    @test CalvanaPlots._bin_intervals(lane_of([1], [1], [:a]), (1.0, 1.0), 5) ==
        lane_of([1], [1], [:a])
end

@testset "a change a little past the tolerance of a column's edge is not on it" begin
    # A column of 0.1: the tolerance of a column, 1.5e-9, and not of a unit, 1.5e-8.
    binned = CalvanaPlots._bin_intervals(
        lane_of([0.0, 0.26, 0.3 + 1e-8], [0.26, 0.3 + 1e-8, 1.0], [:a, :b, :c]),
        (0.0, 1.0),
        10,
    )
    @test binned.category == [:a, :c]
    @test binned.start ≈ [0.0, 0.3]
end

@testset "durations the same within the tolerance of a column tie, and the first wins" begin
    # a holds 0.5 - 4e-9 of the column, b 0.5 + 4e-9: the same within √eps of it, a tie
    # that a, the first, wins; within 1e-9 of it, b would win.
    binned = CalvanaPlots._bin_intervals(
        lane_of([0.0, 0.5 - 4e-9], [0.5 - 4e-9, 1.0], [:a, :b]), (0.0, 1.0), 1
    )
    @test binned.category == [:a]
end

@testset "time uncovered within the tolerance of a column is no gap in its place" begin
    # The gap is the column's second half, after a; a sliver of 4e-9 before a is nothing,
    # or the gap would have come first and won the tie.
    @test CalvanaPlots._bin_intervals(lane_of([4e-9], [0.5], [:a]), (0.0, 1.0), 1) ==
        lane_of([0], [1], [:a])
end
