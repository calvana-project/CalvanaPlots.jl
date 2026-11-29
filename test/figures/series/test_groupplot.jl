# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using Statistics: mean
include(joinpath(@__DIR__, "..", "..", "run_fixture.jl"))

const TIMES = [0.001, 0.002, 0.003]
const KELVIN = [300.0 320.0 310.0; 340.0 350.0 330.0]  # two series, three times

bands(axis) = filter(plot -> plot isa Makie.Band, axis.scene.plots)

@testset "a group's line is its worst series, with the band of its spread" begin
    figure, axis, plot = groupplot(
        TIMES, KELVIN; groups=[1, 1], quantity=CalvanaPlots.TEMPERATURE
    )
    @test plot.values[] == [340.0 350.0 330.0]
    @test axis.ylabel[] == "Temperature (°C)"
    band = only(bands(axis))
    @test Makie.to_value(band.lowerpoints)[1][2] ≈ 300 - 273.15
    @test Makie.to_value(band.upperpoints)[1][2] ≈ 340 - 273.15
    @test Makie.to_value(band.color).alpha ≈ CalvanaPlots._STYLE.band_alpha
    @testset "a margin's worst is its lowest" begin
        plot = groupplot(TIMES, KELVIN; groups=[1, 1], quantity=CalvanaPlots.MARGIN).plot
        @test plot.values[] == [300.0 320.0 310.0]
    end
    @testset "plain numbers take the mean" begin
        @test groupplot(TIMES, KELVIN; groups=[1, 1]).plot.values[] == [320.0 335.0 320.0]
    end
end

@testset "an additive quantity is summed, with no band" begin
    figure, axis, plot = groupplot(
        TIMES, KELVIN; groups=[1, 1], quantity=CalvanaPlots.POWER
    )
    @test plot.values[] == [640.0 670.0 640.0]
    @test isempty(bands(axis))
    @testset "a reduction given draws the band" begin
        figure, axis, plot = groupplot(
            TIMES, KELVIN; groups=[1, 1], quantity=CalvanaPlots.POWER, reduction=sum
        )
        @test length(bands(axis)) == 1
    end
end

@testset "a reduction and a band given win" begin
    plot = groupplot(TIMES, KELVIN; groups=[1, 1], reduction=minimum).plot
    @test plot.values[] == [300.0 320.0 310.0]
    figure, axis, plot = groupplot(TIMES, KELVIN; groups=[1, 1], band=false)
    @test isempty(bands(axis))
    @test groupplot(TIMES, KELVIN; groups=[1, 1], reduction=v -> v[2]).plot.values[] ==
        KELVIN[2:2, :]
end

@testset "each series a group of its own, with no groups" begin
    plot = groupplot(TIMES, KELVIN).plot
    @test plot.values[] == KELVIN
end

@testset "a long series's band keeps its extremes" begin
    count = 4 * CalvanaPlots._STYLE.columns + 1_000
    times = collect(range(0.0, 1.0; length=count))
    values = [zeros(count)'; zeros(count)']
    values[2, 777] = 5.0
    figure, axis, plot = groupplot(times, values; groups=[1, 1])
    upper = Makie.to_value(only(bands(axis)).upperpoints)
    @test length(upper) < count
    @test maximum(point[2] for point in upper) == 5.0
end

@testset "from a run, the Nodes that part the chip, from its start" begin
    (; run) = small_run()
    figure, axis, plot = groupplot(run)
    @test plot.names[] == ["CORE"]
    @test plot.times[][1] == 0.0
    @test plot.values[][1, 1] == 318.15  # the run's initial temperature
    @test axis.ylabel[] == "Temperature (°C)"
    @testset "power, summed over the group's Tiles, at the end of each Step" begin
        each = groupplot(run, [1, 2, 3, 4]; quantity=CalvanaPlots.POWER).plot
        whole = groupplot(run, ["/CORE"]; quantity=CalvanaPlots.POWER).plot
        @test vec(whole.values[]) ≈ vec(sum(each.values[]; dims=1))
        @test whole.times[][1] > 0
    end
    @testset "a quantity a group's line does not read from a run is refused" begin
        @test_throws "reads temperature and power from a run" groupplot(
            run; quantity=CalvanaPlots.MARGIN
        )
    end
    @testset "a Tile number the chip does not hold is refused" begin
        @test_throws "Tile 9 is not on this chip" groupplot(run, [9])
    end
end

@testset "a second call into one axis takes the next colours, its band with it" begin
    figure, axis, first = groupplot(TIMES, KELVIN; groups=[1, 1])
    second = groupplot!(axis, TIMES, KELVIN; groups=[1, 1])
    colors = CalvanaPlots._group_colors()
    @test Makie.RGBf(Makie.to_value(last(bands(axis)).color)) == Makie.RGBf(colors[2])
end
