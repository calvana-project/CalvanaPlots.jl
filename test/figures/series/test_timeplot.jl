# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

include(joinpath(@__DIR__, "..", "..", "run_fixture.jl"))

using CalvanaEngine: records
using CalvanaEngine.Vocabulary: VoltageDomain

"""
    legend_labels(figure) -> Vector{String}

Return the entries of the one legend in `figure`, or nothing where it has none.
"""
function legend_labels(figure)
    legends = filter(block -> block isa Makie.Legend, figure.content)
    isempty(legends) && return nothing
    return [entry.label[] for entry in only(only(legends).entrygroups[])[2]]
end

const TIMEPLOT_RUN = small_run().run

@testset "a run's Tiles over time, in one call" begin
    figure, axis, plot = timeplot(TIMEPLOT_RUN, [1, "/CORE", VoltageDomain(:VDD)])
    @test (axis.xlabel[], axis.ylabel[]) == ("Time (ms)", "Temperature (°C)")
    @test legend_labels(figure) == ["Tile 1", "/CORE", "VDD"]
    @testset "in °C, over the run's times in ms" begin
        points = filter(point -> !isnan(point[1]), Makie.to_value(plot.points))
        @test extrema(point[1] for point in points) == (0.5f0, 3.0f0)
        @test all(30 < point[2] < 60 for point in points)  # from 45 °C, gently
    end
    @testset "a group takes one colour, whatever its Tiles" begin
        # Six Steps: Tile 1's line is points 1 to 7 with its break, /CORE's four 8 to 35,
        # VDD's four 36 to 63.
        colors = Makie.to_value(plot.point_colors)
        @test allunique(colors[[1, 8, 36]])
        @test all(==(colors[8]), colors[8:35]) && all(==(colors[36]), colors[36:63])
    end
end

@testset "a record draws Tile numbers, and refuses a path, which needs a catalog" begin
    record = only(records(TIMEPLOT_RUN))
    figure, axis, plot = timeplot(record, 3)
    @test legend_labels(figure) == ["Tile 3"]
    @test_throws "needs the chip's catalog" timeplot(record, "/CORE")
end

@testset "plain numbers, with no quantity, are drawn as given" begin
    figure, axis, plot = timeplot(1:3, [1.0, 2.0, 4.0])
    @test (axis.xlabel[], axis.ylabel[]) == ("Time (s)", "")
    @test Makie.to_value(plot.points)[3] == Makie.Point2f(3, 4)
    @test legend_labels(figure) == ["Series 1"]
end

@testset "the legend names groups, and stays off past ten by default" begin
    eleven = rand(11, 3)
    @test legend_labels(timeplot(1:3, eleven).figure) === nothing
    @test legend_labels(timeplot(1:3, eleven; legend=true).figure) ==
        ["Series $i" for i in 1:11]
    grouped = timeplot(1:3, eleven; groups=[fill(1, 10); 2], names=["many", "one"])
    @test legend_labels(grouped.figure) == ["many", "one"]
    @test legend_labels(timeplot(1:3, [1.0, 2.0, 3.0]; legend=false).figure) === nothing
end

@testset "a crowded group's lines are faint, so that they read as a band" begin
    plot = timeplot(1:3, rand(12, 3); groups=[fill(1, 11); 2]).plot
    colors = Makie.to_value(plot.point_colors)
    @test colors[1].alpha < 1 && colors[end].alpha == 1
end

@testset "into an existing axis, and at a grid position, keeping labels set" begin
    figure = Makie.Figure()
    axis = Makie.Axis(figure[1, 1]; ylabel="mine")
    plot = timeplot!(axis, TIMEPLOT_RUN, 2)
    @test plot isa CalvanaPlots.TimePlot
    @test (axis.xlabel[], axis.ylabel[]) == ("Time (ms)", "mine")
    placed = timeplot(figure[1, 2], [0.0, 120.0], [1.0, 2.0])
    @test placed.axis.xlabel[] == "Time (min)"
end

@testset "a value given wrong is refused in the call that gives it" begin
    @test_throws "values per series" timeplot(1:3, [1.0, 2.0])
    @test_throws "expected a Quantity" timeplot(1:2, [1.0, 2.0]; quantity=:temperature)
end
