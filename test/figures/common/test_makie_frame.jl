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
    @testset "laneplot!, once and again" begin
        figure = Makie.Figure()
        axis = Makie.Axis(figure[1, 1]; yticks=ticks)
        laneplot!(axis, ["core0"], [0.0], [1.0], ["fft"])
        @test axis.yticks[] == ticks
        laneplot!(axis, ["core1"], [0.0], [1.0], ["fft"])
        @test axis.yticks[] == ticks
    end
    @testset "set by the caller between two calls" begin
        figure = Makie.Figure()
        axis = Makie.Axis(figure[1, 1])
        laneplot!(axis, ["core0"], [0.0], [1.0], ["fft"])
        axis.yticks = ticks
        laneplot!(axis, ["core1"], [0.0], [1.0], ["fft"])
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
    @testset "\"us\" names an axis's µs, with no warning" begin
        figure, axis, _ = timeplot([0.0, 2e-6], [1.0 2.0])
        lanes = @test_logs laneplot!(
            axis, ["core0"], [0.0], [1e-6], ["fft"]; time_unit="us"
        )
        @test lanes.time_unit[] == "µs"
    end
    @testset "a time_unit naming another is warned about, and not used" begin
        figure, axis, _ = timeplot([0.001, 0.002], [1.0 2.0])
        lanes = @test_logs (:warn, r"the axis's time is in ms") laneplot!(
            axis, ["core0"], [0.0], [1.0], ["fft"]; time_unit="s"
        )
        @test lanes.time_unit[] == "ms"
    end
end

@testset "a ! form updates a figure's key, and makes none in the caller's axis" begin
    @testset "timeplot!" begin
        figure, axis, _ = timeplot([1.0, 2.0], [1.0 2.0]; names=["a"])
        timeplot!(axis, [1.0, 2.0], [3.0 4.0]; names=["b"])
        @test [
            entry.label[] for entry in CalvanaPlots._legend_of(axis).entrygroups[][1][2]
        ] == ["a", "b"]
        own = Makie.Axis(figure[2, 1])
        timeplot!(own, [1.0, 2.0], [1.0 2.0]; names=["c"])
        @test !CalvanaPlots._keyed(own)
        @test isempty(CalvanaPlots._key_of(own))
    end
    @testset "laneplot!" begin
        figure, axis, _ = laneplot(["core0"], [0.0], [1.0], ["fft"])
        laneplot!(axis, ["core1"], [0.0], [1.0], ["gemm"])
        @test [
            entry.label[] for entry in CalvanaPlots._legend_of(axis).entrygroups[][1][2]
        ] == ["fft", "gemm"]
        own = Makie.Axis(figure[2, 1])
        laneplot!(own, ["core0"], [0.0], [1.0], ["fft"])
        @test !CalvanaPlots._keyed(own)
    end
    @testset "tilemap!" begin
        stack = stack_geometry(
            [AARegion(AARect(0, 0, 1, 1)), AARegion(AARect(1, 0, 2, 1))],
            [1, 1],
            [(name=:DIE, bottom=0.0, thickness=0.1, fixed=false)],
        )
        figure, axis, _ = tilemap(stack, :DIE; color=[:a, :b])
        tilemap!(
            axis, stack, :DIE; color=[318.15, 358.15], quantity=CalvanaPlots.TEMPERATURE
        )
        @test CalvanaPlots._key_piece(axis, Makie.Colorbar) !== nothing
        @test [
            entry.label[] for entry in CalvanaPlots._legend_of(axis).entrygroups[][1][2]
        ] == ["a", "b"]
        own = Makie.Axis(figure[2, 1])
        tilemap!(own, stack, :DIE; color=[:a, :b])
        @test !CalvanaPlots._keyed(own)
    end
    @testset "sweepplot!" begin
        figure, axis, _ = sweepplot([1.0, 2.0], [1.0 2.0; 3.0 4.0]; names=["x", "y"])
        sweepplot!(axis, [1.0, 2.0], [5.0, 6.0]; names=["z"])
        @test [
            entry.label[] for entry in CalvanaPlots._legend_of(axis).entrygroups[][1][2]
        ] == ["x", "y", "z"]
        own = Makie.Axis(figure[2, 1])
        sweepplot!(own, [1.0, 2.0], [5.0, 6.0]; names=["z"])
        @test !CalvanaPlots._keyed(own)
    end
end

@testset "a ! form makes no key beside the caller's axis: sectionplot!" begin
    figure = Makie.Figure()
    own = Makie.Axis(figure[1, 1])
    stack = stack_geometry(
        [AARegion(AARect(0, 0, 1, 1))],
        [1],
        [(name=:DIE, bottom=0.0, thickness=0.1, fixed=false)],
    )
    sectionplot!(own, stack; profiles=["a" => [300.0]])
    @test !CalvanaPlots._keyed(own)
    @test !any(block -> block isa Makie.Legend, figure.content)
end

@testset "every ! form refuses a wrong legend before drawing, in any axis" begin
    stack = stack_geometry(
        [AARegion(AARect(0, 0, 1, 1))],
        [1],
        [(name=:DIE, bottom=0.0, thickness=0.1, fixed=false)],
    )
    message = "legend is :yes; expected true, false or nothing"
    for draw! in (
        axis -> sweepplot!(axis, [1.0, 2.0], [5.0, 6.0]; legend=:yes),
        axis -> sectionplot!(axis, stack; legend=:yes),
        axis -> tilemap!(axis, stack, :DIE; color=[1.0], legend=:yes),
    )
        axis = Makie.Axis(Makie.Figure()[1, 1])
        @test_throws message draw!(axis)
        @test isempty(axis.scene.plots)
    end
end
