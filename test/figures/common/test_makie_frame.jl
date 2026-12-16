# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using Makie: Makie

@testset "a ! form leaves ticks the caller set" begin
    ticks = ([1.0, 2.0], ["one", "two"])
    @testset "rankplot!" begin
        figure = Makie.Figure()
        axis = Makie.Axis(figure[1, 1]; yticks=ticks)
        rankplot!(axis, ["a", "b"], [1.0, 2.0])
        @test axis.yticks[] == ticks
    end
    @testset "linkplot!" begin
        figure = Makie.Figure()
        axis = Makie.Axis(figure[1, 1]; xticks=ticks, yticks=ticks)
        linkplot!(axis, ["a", "b"], ["x", "y"])
        @test axis.xticks[] == ticks
        @test axis.yticks[] == ticks
    end
    @testset "laneplot!" begin
        figure = Makie.Figure()
        axis = Makie.Axis(figure[1, 1]; yticks=ticks)
        laneplot!(axis, ["core0"], [0.0], [1.0], ["fft"])
        @test axis.yticks[] == ticks
    end
end

@testset "a ! form names the ticks still automatic, and its own again" begin
    figure = Makie.Figure()
    axis = Makie.Axis(figure[1, 1])
    laneplot!(axis, ["core0"], [0.0], [1.0], ["fft"])
    @test last(axis.yticks[]) == ["core0"]
    laneplot!(axis, ["core1"], [0.0], [1.0], ["fft"])
    @test last(axis.yticks[]) == ["core0", "core1"]
end

@testset "a ! form titles an axis only where it has no title" begin
    figure = Makie.Figure()
    axis = Makie.Axis(figure[1, 1]; xlabel="Seconds")
    timeplot!(axis, [1.0, 2.0], [300.0 310.0]; quantity=CalvanaPlots.TEMPERATURE)
    @test axis.xlabel[] == "Seconds"
    @test axis.ylabel[] == "Temperature (°C)"
end

@testset "an axis has one time unit, whichever figures draw time into it" begin
    @testset "lanes drawn under a timeplot take its unit" begin
        figure, axis, _ = timeplot([0.001, 0.002], [1.0 2.0])
        lanes = laneplot!(axis, ["core0"], [0.0], [1.0], ["fft"])
        @test lanes.time_unit[] == "ms"
        @test lanes.stops[] == [1000.0]
    end
    @testset "a timeplot drawn over lanes takes theirs" begin
        figure, axis, _ = laneplot(["core0"], [0.0], [2.0], ["fft"])
        line = timeplot!(axis, [0.001, 0.002], [1.0 2.0])
        @test line.shown_time_unit[].unit == "s"
    end
    @testset "a time_unit naming another is warned about, and not used" begin
        figure, axis, _ = timeplot([0.001, 0.002], [1.0 2.0])
        lanes = @test_logs (:warn, r"the axis's time is in ms") laneplot!(
            axis, ["core0"], [0.0], [1.0], ["fft"]; time_unit="s"
        )
        @test lanes.time_unit[] == "ms"
    end
end
