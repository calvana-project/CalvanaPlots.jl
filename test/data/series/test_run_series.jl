# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

include(joinpath(@__DIR__, "..", "..", "run_fixture.jl"))

using CalvanaEngine: records
using CalvanaEngine.Simulation: tile_temperatures, times

@testset "a run's series: from its start, a row of temperatures per Tile selected" begin
    (; run) = small_run()
    series = CalvanaPlots._run_series(run, [2, "/CORE"])
    @test series.times == [0.0; times(run)]
    tiles = [2, 1, 2, 3, 4]
    @test series.values == [run.initial_temperature[tiles] tile_temperatures(run)[tiles, :]]
    @test (series.groups, series.names) ==
        ([1, 2, 2, 2, 2], ["/CORE on DIE (Tile 2)", "/CORE"])
    @testset "a record from where its call began, with Tile numbers alone" begin
        record = only(records(run))
        series = CalvanaPlots._run_series(record, 3)
        @test series.times == [record.first_step * record.dt; times(record)]
        @test series.values == [record.start[[3]] tile_temperatures(record)[[3], :]]
        @test_throws "needs the chip's catalog" CalvanaPlots._run_series(record, "/CORE")
    end
    @testset "a record of a later call starts where that call began" begin
        simulate!(run, 0.001; F=(CLK=2e9,))
        later = records(run)[2]
        @test CalvanaPlots._run_series(later, 1).times[1] == later.first_step * later.dt > 0
    end
    @testset "the last Tile is on the chip" begin
        @test size(CalvanaPlots._run_series(run, 5).values, 1) == 1
    end
    @testset "a Tile the chip does not hold is refused, naming the count" begin
        @test_throws "Tile 9 is not on this chip, which has 5 Tiles" CalvanaPlots._run_series(
            run, 9
        )
        @test_throws ArgumentError CalvanaPlots._run_series(run, 0)
    end
end
