# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

@testset "series are one line, broken after each, their times in the unit shown" begin
    times = [0.001, 0.002]
    values = [300.0 310.0; 320.0 330.0]
    lines = CalvanaPlots._series_lines(times, values, [1, 2], 1e-3, 10)
    @test lines.x[[1, 2, 4, 5]] == [1.0, 2.0, 1.0, 2.0] && all(isnan, lines.x[[3, 6]])
    # The values as given, in the figure's units: they were converted from the engine's.
    @test lines.y[[1, 2, 4, 5]] == [300.0, 310.0, 320.0, 330.0]
    @test lines.group == [1, 1, 1, 2, 2, 2]
    @testset "the caller's values are left as they were" begin
        @test values == [300.0 310.0; 320.0 330.0]
    end
end

@testset "an infinite value is drawn as a gap" begin
    lines = CalvanaPlots._series_lines([0.0, 1.0, 2.0], [1.0 Inf 3.0], [1], 1.0, 1000)
    @test isequal(lines.y, [1.0, NaN, 3.0, NaN])
end

@testset "a long series is downsampled, its peak kept" begin
    times = collect(1.0:10_000.0)
    values = zeros(1, 10_000)
    values[7_777] = 1.0
    lines = CalvanaPlots._series_lines(times, values, [1], 1.0, 100)
    @test length(lines.x) <= 4 * 100 + 1
    @test 7_777.0 in lines.x && maximum(filter(!isnan, lines.y)) == 1.0
end

@testset "series are refused where their shapes or groups disagree" begin
    check(values; groups=nothing, names=nothing) = CalvanaPlots._check_series(
        [1, 2], CalvanaPlots._series_matrix(values), groups, names
    )
    @test check([1.0, 2.0]) === nothing
    @test_throws "a time is NaN; expected finite times" CalvanaPlots._check_series(
        [1.0, NaN], ones(1, 2), nothing, nothing
    )
    @test_throws "a time is Inf" CalvanaPlots._check_series(
        [1.0, Inf], ones(1, 2), nothing, nothing
    )
    @test_throws "3 values per series for 2 times" check([1.0, 2.0, 3.0])
    @test_throws DimensionMismatch check([1.0, 2.0, 3.0])
    @test_throws "1 groups for 2 series" check([1.0 2.0; 3.0 4.0]; groups=[1])
    @test_throws DimensionMismatch check([1.0 2.0; 3.0 4.0]; groups=[1, 1, 2])
    @test_throws "a group number is 0" check([1.0 2.0; 3.0 4.0]; groups=[0, 1])
    @test_throws "1 names for 2 groups" check(
        [1.0 2.0; 3.0 4.0]; groups=[1, 2], names=["a"]
    )
    @test_throws "1 names for 2 groups" check([1.0 2.0; 3.0 4.0]; names=["a"])
end
