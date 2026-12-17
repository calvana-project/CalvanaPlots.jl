# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using Makie: Makie

include(joinpath(@__DIR__, "..", "..", "run_fixture.jl"))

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
        tilemap!(axis, stack, :DIE; color=[45.0, 85.0], quantity=CalvanaPlots.TEMPERATURE)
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

@testset "a plot joining an axis takes the axis's units, where it names none" begin
    stack = stack_geometry(
        [AARegion(AARect(0, 0, 1, 1))],
        [1],
        [(name=:DIE, bottom=0.0, thickness=0.1, fixed=false)],
    )
    T = CalvanaPlots.TEMPERATURE
    # Each figure's ! form, drawing into the axis it is given with the units named, if any.
    draws = (
        timeplot=(axis; kw...) -> timeplot!(axis, [1.0, 2.0], [300.0, 310.0]; kw...),
        groupplot=(axis; kw...) -> groupplot!(axis, [1.0, 2.0], [300.0 310.0]; kw...),
        leadplot=(axis; kw...) ->
            leadplot!(axis, [1.0, 2.0], [300.0 310.0; 301.0 309.0]; kw...),
        rankplot=(axis; kw...) -> rankplot!(axis, ["a"], [300.0]; kw...),
        tornadoplot=(axis; kw...) -> tornadoplot!(axis, ["a"], [300.0], [310.0]; kw...),
        laneplot=(axis; kw...) -> laneplot!(axis, ["c"], [0.0], [1.0], ["fft"]; kw...),
        tilemap=(axis; kw...) -> tilemap!(axis, stack, :DIE; color=[300.0], kw...),
        sectionplot=(axis; kw...) ->
            sectionplot!(axis, stack; profiles=["a" => [300.0]], kw...),
        sweepplot=(axis; kw...) -> sweepplot!(axis, [1.0, 2.0], [300.0, 310.0]; kw...),
        paretoplot=(axis; quantity, kw...) ->
            paretoplot!(axis, [1.0, 2.0], [300.0, 310.0]; cost_quantity=quantity, kw...),
        # A Sankey diagram's quantity adds up: a power, not the temperature of the others.
        sankeyplot=(axis; quantity, kw...) ->
            sankeyplot!(axis, ["a"], ["b"], [1.0]; quantity=CalvanaPlots.POWER, kw...),
        stackplot3d=(axis; kw...) -> stackplot3d!(axis, stack; color=[300.0], kw...),
    )
    new_axis(name) =
        (name === :stackplot3d ? Makie.LScene : Makie.Axis)(Makie.Figure()[1, 1])
    @testset "$name" for (name, draw!) in pairs(draws)
        axis = new_axis(name)
        draw!(axis; quantity=T, units=:engine)
        # It took :plot, the default, whatever the plots already there worked in.
        @test draw!(axis; quantity=T).units[] === :engine
        @test draw!(axis; quantity=T, units=nothing).units[] === :engine
        @testset "units named win; an axis holding no plot gives :plot" begin
            @test draw!(axis; quantity=T, units=:plot).units[] === :plot
            @test draw!(new_axis(name); quantity=T).units[] === :plot
        end
    end
    @testset "a run's values are converted into the axis's units" begin
        (; run, chip) = small_run()
        figure, axis, kelvin = rankplot(run; units=:engine)
        compared = rankplot!(axis, run)
        @test compared.units[] === :engine
        @test compared[2][] == kelvin[2][]  # in K, as the ranking it joins
        @testset "a map's and a section's, as a ranking's" begin
            _, axis, kelvin = tilemap(run, chip, :DIE; moment=:last, units=:engine)
            compared = tilemap!(axis, run, chip, :DIE; moment=:last)
            @test compared.units[] === :engine
            shown = Makie.to_value(compared.tile_values)
            @test isequal(shown, Makie.to_value(kelvin.tile_values))
            @test all(>(273.15), filter(isfinite, shown))  # in K: the run starts at 318.15
            _, axis, kelvin = sectionplot(
                run, chip; columns=:average, moment=:last, units=:engine
            )
            compared = sectionplot!(axis, run, chip; columns=:average, moment=:last)
            @test compared.units[] === :engine
            @test compared.profiles[] == kelvin.profiles[]
        end
    end
    @testset "the first plot's units, whatever the later plots named" begin
        axis = Makie.Axis(Makie.Figure()[1, 1])
        rankplot!(axis, ["a"], [300.0]; quantity=T, units=:engine)
        rankplot!(axis, ["a"], [27.0]; quantity=T, units=:plot)
        @test rankplot!(axis, ["a"], [300.0]; quantity=T).units[] === :engine
    end
end
