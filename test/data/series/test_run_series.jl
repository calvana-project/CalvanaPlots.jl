# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

include(joinpath(@__DIR__, "..", "..", "run_fixture.jl"))

using CalvanaEngine: records
using CalvanaEngine.Simulation: tile_temperatures, times

@testset "a run's series: its times, and a row of temperatures per Tile selected" begin
    (; run) = small_run()
    series = CalvanaPlots._run_series(run, [2, "/CORE"])
    @test series.times == times(run)
    @test series.values == tile_temperatures(run)[[2, 1, 2, 3, 4], :]
    @test (series.groups, series.names) == ([1, 2, 2, 2, 2], ["Tile 2", "/CORE"])
    @testset "a record gives Tile numbers alone" begin
        record = only(records(run))
        @test CalvanaPlots._run_series(record, 3).values ==
            tile_temperatures(record)[[3], :]
        @test_throws "needs the chip's catalog" CalvanaPlots._run_series(record, "/CORE")
    end
end
