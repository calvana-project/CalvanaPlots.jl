# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

@testset "each group reduced at each Step, with its lowest and highest" begin
    values = [1.0 5.0; 4.0 2.0; 9.0 0.0]  # three series, two Steps
    series = CalvanaPlots._reduced_series(
        step -> view(values, :, step), 2, [[1, 2], [3]], maximum, true
    )
    @test series.values == [4.0 5.0; 9.0 0.0]
    @test series.low == [1.0 2.0; 9.0 0.0]
    @test series.high == [4.0 5.0; 9.0 0.0]
    @testset "no band, no extremes" begin
        plain = CalvanaPlots._reduced_series(step -> values[:, step], 2, [[1]], sum, false)
        @test plain.low === plain.high === nothing
    end
end

@testset "group numbers per series become each group's series" begin
    @test CalvanaPlots._series_members([2, 1, 2], 3) == [[2], [1, 3]]
    @test CalvanaPlots._series_members(nothing, 2) == [[1], [2]]
end
