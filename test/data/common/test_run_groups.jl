# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

include(joinpath(@__DIR__, "..", "..", "run_fixture.jl"))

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

@testset "a value that is not finite takes no part in a group's value or band" begin
    values = [1.0 5.0 NaN; NaN 2.0 NaN; 9.0 Inf -Inf]  # three series, three Steps
    series = CalvanaPlots._reduced_series(
        step -> view(values, :, step), 3, [[1, 2, 3]], maximum, true
    )
    # The worst and the band were NaN, or infinite, wherever one value was.
    @test isequal(series.values, [9.0 5.0 NaN])
    @test isequal(series.low, [1.0 2.0 NaN]) && isequal(series.high, [9.0 5.0 NaN])
    @testset "a sum with a value left out is a gap, not a short sum" begin
        summed = CalvanaPlots._reduced_series(
            step -> view(values, :, step), 3, [[1, 2]], sum, false
        )
        @test isequal(summed.values, [NaN 7.0 NaN])
    end
    @testset "a reduction is given the finite values only, never none" begin
        seen = Vector{Float64}[]
        CalvanaPlots._reduced_series(
            step -> view(values, :, step),
            3,
            [[1, 2, 3]],
            v -> (push!(seen, copy(v)); 0.0),
            false,
        )
        @test seen == [[1.0, 9.0], [5.0, 2.0]]
    end
end

@testset "values from the engine are converted before they are reduced" begin
    kelvin = [300.0 310.0; 320.0 330.0]
    series = CalvanaPlots._reduced_series(
        step -> view(kelvin, :, step),
        2,
        [[1, 2]],
        v -> v[1],
        false;
        quantity=CalvanaPlots.TEMPERATURE,
    )
    @test series.values ≈ [26.85 36.85]
end

@testset "a run's groups carry the path they are matched by" begin
    (; run) = two_node_run()
    groups = CalvanaPlots._run_groups(run, nothing)
    @test groups.names == ["CORE", "CACHE"]
    @test groups.paths == ["/SOC/CORE", "/SOC/CACHE"]
    @test CalvanaPlots._run_groups(run, ["/SOC/CORE"]).paths == ["/SOC/CORE"]
end
