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

@testset "a run's groups carry the path they are matched by" begin
    (; run) = two_node_run()
    groups = CalvanaPlots._run_groups(run, nothing)
    @test groups.names == ["CORE", "CACHE"]
    @test groups.paths == ["/SOC/CORE", "/SOC/CACHE"]
    @test CalvanaPlots._run_groups(run, ["/SOC/CORE"]).paths == ["/SOC/CORE"]
end
