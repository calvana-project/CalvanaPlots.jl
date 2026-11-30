# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

include(joinpath(@__DIR__, "..", "..", "run_fixture.jl"))

const BLOCKS = [92.0 80.0; 75.0 95.0; 71.0 70.0]  # three blocks, two times

@testset "a lead's line, coloured by the block that leads" begin
    figure, axis, plot = leadplot([1.0, 2.0], BLOCKS; names=["GPU", "NPU", "IO"])
    @test plot.names[] == ["GPU", "NPU"]
    @test isequal(plot.values[], [17.0 15.0; NaN 15.0])
    colors = CalvanaPlots._group_colors()
    @test Makie.to_value(plot.colors) == [colors[1], colors[2]]  # each block's own colour
    @test axis.ylabel[] == "Lead"
    @testset "a temperature's lead, in K" begin
        figure, axis, plot = leadplot(
            [1.0, 2.0], BLOCKS .+ 273.15; quantity=CalvanaPlots.TEMPERATURE
        )
        @test axis.ylabel[] == "Lead (K)"
        @test plot.values[][1, 1] ≈ 17.0
    end
    @testset "a margin leads by its least" begin
        plot = leadplot([1.0, 2.0], BLOCKS; quantity=CalvanaPlots.MARGIN).plot
        @test plot.names[] == ["Series 3"]
    end
    @testset "blocks are a group's reduced series" begin
        series = [92.0 80.0; 60.0 60.0; 75.0 95.0; 71.0 70.0]
        plot = leadplot(
            [1.0, 2.0], series; groups=[1, 1, 2, 3], quantity=CalvanaPlots.TEMPERATURE
        ).plot
        @test plot.values[][1, 1] ≈ 17.0
    end
end

@testset "from a run, the Nodes that part the chip" begin
    (; run) = two_node_run()
    figure, axis, plot = leadplot(run)
    @test issubset(plot.names[], ["CORE", "CACHE"])
    @test axis.ylabel[] == "Lead (K)"
    @test all(value -> isnan(value) || value >= 0, plot.values[])
end

@testset "fewer than two blocks draw nothing, with a warning" begin
    (; run) = small_run()
    plot = @test_logs (:warn, r"a lead needs at least two blocks") leadplot(run).plot
    @test size(plot.values[], 1) == 0
end
