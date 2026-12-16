# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

include(joinpath(@__DIR__, "..", "..", "run_fixture.jl"))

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
    trough = CalvanaPlots._map_values(run, chip, CalvanaPlots.POWER, :trough)
    @test trough ≈ reduce((a, b) -> min.(a, b), each)
    @testset "at the Step of the chip's largest total power" begin
        busiest = argmax(sum.(each))
        @test CalvanaPlots._map_values(run, chip, CalvanaPlots.POWER, :total_peak) ≈
            each[busiest]
    end
    @testset "power density is the power per area, in W/m²" begin
        for moment in (:peak, :trough, :average, :last)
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

@testset "a map of a total: of the chip's power, never of a temperature" begin
    (; run, chip) = small_run()
    @test_throws "does not add up" CalvanaPlots._map_values(
        run, chip, CalvanaPlots.TEMPERATURE, :total_peak
    )
    @testset "a power density at the Step of the chip's largest total power" begin
        density = CalvanaPlots._map_values(
            run, chip, CalvanaPlots.POWER_DENSITY, :total_peak
        )
        watts = CalvanaPlots._map_values(run, chip, CalvanaPlots.POWER, :total_peak)
        @test density[1:4] ≈ watts[1:4] ./ 25e-6  # each Tile is 25 mm²
    end
end
