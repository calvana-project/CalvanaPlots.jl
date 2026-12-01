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
    @testset "touching intervals of one category are not joined where nothing is reduced" begin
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
