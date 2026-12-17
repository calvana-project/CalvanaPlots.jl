# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using Statistics: mean
using CalvanaEngine.Simulation: dynamic_power_per_step, static_power_per_step
include(joinpath(@__DIR__, "..", "..", "run_fixture.jl"))

const TIMES = [0.001, 0.002, 0.003]
const SERIES = [300.0 320.0 310.0; 340.0 350.0 330.0]  # two series, three times

bands(plot) = filter(child -> child isa Makie.Band, plot.plots)

@testset "a group's line is its worst series, with the band of its spread" begin
    figure, axis, plot = groupplot(
        TIMES, SERIES; groups=[1, 1], quantity=CalvanaPlots.TEMPERATURE
    )
    hottest = plot  # a name no nested testset reassigns
    @test plot isa CalvanaPlots.GroupPlot
    @test plot.values[] == [340.0 350.0 330.0]
    @test axis.ylabel[] == "Temperature (°C)"
    band = only(bands(plot))
    lower, upper = Makie.to_value(band.lowerpoints), Makie.to_value(band.upperpoints)
    @test lower[1][1] ≈ 1.0  # 0.001 s, on an axis in ms
    # In the plot's units, as given: the band was converted, as if the values were in K.
    @test lower[1][2] ≈ 300 && upper[1][2] ≈ 340
    @test Makie.to_value(band.color).alpha ≈ CalvanaPlots._STYLE.band_alpha
    @test Makie.translation(band)[][3] < 0  # behind the lines
    @testset "a margin's worst is its lowest" begin
        plot = groupplot(TIMES, SERIES; groups=[1, 1], quantity=CalvanaPlots.MARGIN).plot
        @test plot.values[] == [300.0 320.0 310.0]
    end
    @testset "plain numbers take the mean" begin
        @test groupplot(TIMES, SERIES; groups=[1, 1]).plot.values[] == [320.0 335.0 320.0]
    end
    @testset "deleting the plot removes its lines and bands together" begin
        delete!(axis, hottest)
        @test isempty(axis.scene.plots)
    end
end

@testset "an additive quantity is summed, with no band" begin
    plot = groupplot(TIMES, SERIES; groups=[1, 1], quantity=CalvanaPlots.POWER).plot
    @test plot.values[] == [640.0 670.0 640.0]
    @test isempty(bands(plot))
    @testset "a reduction given, or band set, draws it" begin
        given = groupplot(
            TIMES, SERIES; groups=[1, 1], quantity=CalvanaPlots.POWER, reduction=sum
        ).plot
        @test length(bands(given)) == 1
        power = CalvanaPlots.POWER
        forced = groupplot(TIMES, SERIES; groups=[1, 1], quantity=power, band=true).plot
        @test length(bands(forced)) == 1
    end
end

@testset "a reduction and a band given win" begin
    plot = groupplot(TIMES, SERIES; groups=[1, 1], reduction=minimum).plot
    @test plot.values[] == [300.0 320.0 310.0]
    @test isempty(bands(groupplot(TIMES, SERIES; groups=[1, 1], band=false).plot))
    @test groupplot(TIMES, SERIES; groups=[1, 1], reduction=v -> v[2]).plot.values[] ==
        SERIES[2:2, :]
    @testset "a reduction that changes its argument leaves the caller's values" begin
        values = copy(SERIES)
        groupplot(TIMES, values; groups=[1, 1], reduction=v -> first(sort!(v; rev=true)))
        @test values == SERIES
    end
end

@testset "a group with a value not finite has a gap there, whatever the reduction" begin
    values = [1.0 NaN 3.0; 2.0 2.0 Inf]  # one group of two series, three times
    # A caller's sum, unknown to the figure, drew 2.0 at the second time, short of a value.
    for (reduction, expected) in ((v -> sum(v), 3.0), (maximum, 2.0), (sum, 3.0))
        plot = groupplot(TIMES, values; groups=[1, 1], reduction, band=true).plot
        @test isequal(plot.values[], [expected NaN NaN])
    end
end

@testset "groups are checked as a timeplot checks them" begin
    @test_throws DimensionMismatch groupplot(TIMES, SERIES; groups=[1])
    @test_throws ArgumentError groupplot(TIMES, SERIES; groups=[0, 1])
    @test_throws ArgumentError groupplot(TIMES, SERIES; quantity=5)
    @testset "a group number with no series is a gap" begin
        plot = groupplot(TIMES, SERIES; groups=[1, 3]).plot
        @test all(isnan, plot.values[][2, :])
    end
end

@testset "each series a group of its own, with no groups" begin
    @test groupplot(TIMES, SERIES).plot.values[] == SERIES
end

@testset "a long series's band keeps its extremes, in order" begin
    count = 4 * CalvanaPlots._STYLE.columns + 1_000
    times = collect(range(0.0, 1.0; length=count))
    values = zeros(2, count)
    values[2, 777] = 5.0
    values[1, 555] = -5.0
    band = only(bands(groupplot(times, values; groups=[1, 1]).plot))
    upper, lower = Makie.to_value(band.upperpoints), Makie.to_value(band.lowerpoints)
    @test length(upper) < count
    @test maximum(point[2] for point in upper) == 5.0
    @test minimum(point[2] for point in lower) == -5.0
    @test issorted(first.(upper))
end

@testset "timeplot's keywords reach the lines" begin
    figure, axis, plot = groupplot(
        TIMES, SERIES; groups=[1, 1], axis=(; title="Die"), time_unit="s", legend=false
    )
    @test axis.title[] == "Die"
    @test axis.xlabel[] == "Time (s)"
    @test !any(block -> block isa Makie.Legend, figure.content)
end

@testset "from a run, the Nodes that part the chip, from its start" begin
    (; run) = two_node_run()
    @test CalvanaPlots._run_groups(run, nothing) == (
        members=[[1, 2, 3, 4], [5, 6, 7, 8]],
        names=["CORE", "CACHE"],
        paths=["/SOC/CORE", "/SOC/CACHE"],
    )
    figure, axis, plot = groupplot(run)
    @test plot.names[] == ["CORE", "CACHE"]
    @test plot.times[][1] == 0.0
    @test plot.values[][:, 1] ≈ [45.0, 45.0]  # the run's initial 318.15 K, in °C
    @test axis.ylabel[] == "Temperature (°C)"
    @testset "in the engine's units, in K, the axis saying so" begin
        figure, axis, kelvin = groupplot(run; units=:engine)
        @test kelvin.values[][:, 1] == [318.15, 318.15]
        @test axis.ylabel[] == "Temperature (K)"
    end
    @testset "a reduction sees the values in the figure's units" begin
        seen = Float64[]
        groupplot(run; reduction=v -> (append!(seen, v); maximum(v)))
        @test minimum(seen) ≈ 45.0  # the initial temperature, in °C: it saw kelvin
    end
    @testset "power, the Tiles' shares as the engine's tile_power gives them" begin
        (; run) = small_run()
        chip_power = run.simulator.chip_power
        engine = CalvanaEngine.tile_power(
            chip_power,
            Matrix(dynamic_power_per_step(run)),
            Matrix(static_power_per_step(run)),
        ).total
        each = groupplot(run, [1, 2, 3, 4]; quantity=CalvanaPlots.POWER).plot
        @test each.values[] ≈ engine[1:4, :]
        whole = groupplot(run, ["/CORE"]; quantity=CalvanaPlots.POWER).plot
        @test vec(whole.values[]) ≈ vec(sum(engine[1:4, :]; dims=1))
        @test whole.times[][1] > 0
    end
    @testset "a quantity a group's line does not read from a run is refused" begin
        @test_throws "reads temperature and power from a run" groupplot(
            run; quantity=CalvanaPlots.MARGIN
        )
    end
    @testset "a Tile number the chip does not hold is refused" begin
        @test_throws "Tile 99 is not on this chip" groupplot(run, [99])
    end
end

@testset "a second call into one axis takes the next colours, its band with it" begin
    figure, axis, first_plot = groupplot(TIMES, SERIES; groups=[1, 1])
    second = groupplot!(axis, TIMES, SERIES; groups=[1, 1])
    @test second isa CalvanaPlots.GroupPlot
    colors = CalvanaPlots._group_colors()
    @test Makie.RGBf(Makie.to_value(only(bands(second)).color)) == Makie.RGBf(colors[2])
    @testset "and a timeplot beside it counts them" begin
        lines = timeplot!(axis, TIMES, SERIES[1:1, :])
        @test Makie.to_value(lines.colors)[1] == colors[3]
    end
end

@testset "groupplot drawn into a cell of a figure" begin
    figure = Makie.Figure()
    axis, plot = groupplot(figure[1, 2], [1.0, 2.0], [1.0 2.0; 3.0 4.0; 0.0 1.0])
    @test plot isa CalvanaPlots.GroupPlot
end
