# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

include(joinpath(@__DIR__, "..", "..", "run_fixture.jl"))

@testset "each Tile's value at a moment" begin
    values = [1.0 5.0 3.0; 4.0 2.0 6.0]  # two Tiles, three Steps
    moment(m) = CalvanaPlots._moment_values(values, m)
    @test moment(:peak) == [5.0, 6.0]
    @test moment(:average) == [3.0, 4.0]
    @test moment(:last) == [3.0, 6.0]
    @test moment(2) == [5.0, 2.0]
end

@testset "a moment not among those named is refused" begin
    check(m) = CalvanaPlots._check_moment(m, 3)
    @test check(:peak) === check(:average) === check(:last) === check(3) === nothing
    @test_throws "moment is 0" check(0)
    @test_throws "moment is 4" check(4)
    @test_throws "moment is true" check(true)
    @test_throws "moment is :hottest" check(:hottest)
    @test_throws "the run has no Step" CalvanaPlots._check_moment(:peak, 0)
end

@testset "a Tile's average power is its inputs' average through the engine" begin
    (; run, chip) = small_run()
    steps = size(CalvanaEngine.Simulation.tile_temperatures(run), 2)
    each = [
        CalvanaPlots._map_values(run, chip, CalvanaPlots.POWER, step) for step in 1:steps
    ]
    average = CalvanaPlots._map_values(run, chip, CalvanaPlots.POWER, :average)
    @test average ≈ sum(each) ./ steps
    peak = CalvanaPlots._map_values(run, chip, CalvanaPlots.POWER, :peak)
    @test peak ≈ reduce((a, b) -> max.(a, b), each)
    @testset "power density is the power per area, in W/m²" begin
        for moment in (:peak, :average, :last)
            density = CalvanaPlots._map_values(
                run, chip, CalvanaPlots.POWER_DENSITY, moment
            )
            watts = CalvanaPlots._map_values(run, chip, CalvanaPlots.POWER, moment)
            @test density[1:4] ≈ watts[1:4] ./ 25e-6  # each Tile is 25 mm²
        end
    end
end

@testset "a peak reaches the last Step" begin
    (; run, chip) = small_run(; busy_last=true)
    @test CalvanaPlots._map_values(run, chip, CalvanaPlots.POWER, :peak) ≈
        CalvanaPlots._map_values(run, chip, CalvanaPlots.POWER, :last)
end
