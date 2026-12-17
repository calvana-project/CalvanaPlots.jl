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

@testset "a value not finite leaves a gap in its group, whatever the reduction" begin
    values = [1.0 5.0 NaN; NaN 2.0 NaN; 9.0 Inf -Inf]  # three series, three Steps
    series = CalvanaPlots._reduced_series(
        step -> view(values, :, step), 3, [[1, 2, 3]], maximum, true
    )
    # The worst was 9.0 at the first Step, of the finite values alone, drawn as if whole.
    @test isequal(series.values, [NaN NaN NaN])
    @test isequal(series.low, [NaN NaN NaN]) && isequal(series.high, [NaN NaN NaN])
    @testset "a group whose values are all finite at a Step is drawn there" begin
        kept = CalvanaPlots._reduced_series(
            step -> view(values, :, step), 3, [[1, 2], [1]], maximum, true
        )
        @test isequal(kept.values, [NaN 5.0 NaN; 1.0 5.0 NaN])
        @test isequal(kept.low, [NaN 2.0 NaN; 1.0 5.0 NaN])
    end
    @testset "the built-in sum, and a caller's sum, alike" begin
        for reduction in (sum, v -> sum(v))
            summed = CalvanaPlots._reduced_series(
                step -> view(values, :, step), 3, [[1, 2]], reduction, false
            )
            @test isequal(summed.values, [NaN 7.0 NaN])
        end
    end
    @testset "a reduction is given only a group whose values are all finite" begin
        seen = Vector{Float64}[]
        CalvanaPlots._reduced_series(
            step -> view(values, :, step),
            3,
            [[1, 2], [3]],
            v -> (push!(seen, copy(v)); 0.0),
            false,
        )
        @test seen == [[9.0], [5.0, 2.0]]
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

"""
    reducing_allocations(nsteps) -> Int

Return how many allocations `_reduced_series` makes converting and reducing two groups of
three series of temperatures over `nsteps` *Steps*, after a first call.
"""
function reducing_allocations(nsteps)
    kelvin = fill(300.0, 3, nsteps)
    column = step -> view(kelvin, :, step)
    reduce() = CalvanaPlots._reduced_series(
        column, nsteps, [[1], [2, 3]], maximum, false; quantity=CalvanaPlots.TEMPERATURE
    )
    reduce()
    return Base.@allocations reduce()
end

# How many allocations `_reduced_series` made when last measured, on Julia 1.12.7 on
# 2026-12-17, the same with coverage on and for any number of Steps. A change that
# legitimately allocates more fails this test on purpose: measure again, and raise the
# figure here in the same change.
const REDUCING_ALLOCATIONS = 19

"""How far above its measured figure an allocation count may go before a test fails."""
const ALLOCATION_MARGIN = 0.02

@testset "a run's conversion is looked up once, not at each Step" begin
    # It was looked up for each group at each Step, two allocations each.
    @test reducing_allocations(4000) <= REDUCING_ALLOCATIONS * (1 + ALLOCATION_MARGIN)
end

@testset "a run's groups carry the path they are matched by" begin
    (; run) = two_node_run()
    groups = CalvanaPlots._run_groups(run, nothing)
    @test groups.names == ["CORE", "CACHE"]
    @test groups.paths == ["/SOC/CORE", "/SOC/CACHE"]
    @test CalvanaPlots._run_groups(run, ["/SOC/CORE"]).paths == ["/SOC/CORE"]
end
