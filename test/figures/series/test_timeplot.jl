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
    @testset "each series a group of its own, in a colour of its own" begin
        colors = Makie.to_value(timeplot(1:3, [1.0 2 3; 4 5 6; 7 8 9]).plot.point_colors)
        @test allunique(colors[[1, 5, 9]])  # three points and a break each
    end
    @testset "no times draws an empty line, in seconds" begin
        figure, axis, plot = timeplot(Float64[], Float64[])
        @test axis.xlabel[] == "Time (s)"
    end
end

@testset "a long series is downsampled in the figure, its peak kept" begin
    count = 4 * CalvanaPlots._STYLE.columns + 1_000
    values = zeros(count)
    values[3_333] = 1.0
    times = collect(range(0.1, 1.0; length=count))  # in s, shown in s
    points = Makie.to_value(timeplot(times, values).plot.points)
    @test length(points) <= 4 * CalvanaPlots._STYLE.columns + 1
    @test Makie.Point2f(times[3_333], 1) in points
end

@testset "the legend names groups, and stays off past ten by default" begin
    eleven = rand(11, 3)
    @test legend_labels(timeplot(1:3, eleven).figure) === nothing
    @test legend_labels(timeplot(1:3, eleven; legend=true).figure) ==
        ["Series $i" for i in 1:11]
    grouped = timeplot(1:3, eleven; groups=[fill(1, 10); 2], names=["many", "one"])
    @test legend_labels(grouped.figure) == ["many", "one"]
    @test legend_labels(timeplot(1:3, [1.0, 2.0, 3.0]; legend=false).figure) === nothing
    @testset "at the style's limit, still shown" begin
        most = CalvanaPlots._STYLE.legend_max_entries
        @test length(legend_labels(timeplot(1:3, ones(most, 3)).figure)) == most
    end
    @testset "one entry per group, however many names" begin
        @test legend_labels(timeplot(1:3, ones(2, 3); names=["a", "b", "c"]).figure) ==
            ["a", "b"]
    end
    @testset "each entry's swatch is its group's colour, opaque" begin
        figure, axis, plot = timeplot(1:3, ones(12, 3); groups=[fill(1, 11); 2])
        legend = only(filter(block -> block isa Makie.Legend, figure.content))
        swatches = [
            entry.elements[1].linecolor[] for entry in only(legend.entrygroups[])[2]
        ]
        colors = Makie.to_value(plot.point_colors)
        @test Makie.RGBf(swatches[1]) == Makie.RGBf(colors[1]) && swatches[1].alpha == 1
        @test swatches[2] == colors[end]
    end
end

@testset "a crowded group's lines are faint, so that they read as a band" begin
    plot = timeplot(1:3, rand(12, 3); groups=[fill(1, 11); 2]).plot
    colors = Makie.to_value(plot.point_colors)
    @test colors[1].alpha < 1 && colors[end].alpha == 1
    @testset "a group of exactly the style's crowd is not yet faint" begin
        crowd = CalvanaPlots._STYLE.crowded_group
        plot = timeplot(1:3, ones(crowd, 3); groups=fill(1, crowd)).plot
        @test Makie.to_value(plot.point_colors)[1].alpha == 1
    end
end

@testset "into an existing axis, and at a grid position, keeping labels set" begin
    figure = Makie.Figure()
    axis = Makie.Axis(figure[1, 1]; ylabel="mine")
    plot = timeplot!(axis, TIMEPLOT_RUN, 2)
    @test plot isa CalvanaPlots.TimePlot
    @test (axis.xlabel[], axis.ylabel[]) == ("Time (ms)", "mine")
    labelled = Makie.Axis(figure[2, 1]; xlabel="when")
    timeplot!(labelled, TIMEPLOT_RUN, 2)
    @test labelled.xlabel[] == "when"
    placed = timeplot(figure[1, 2], [0.0, 120.0], [1.0, 2.0])
    @test placed.axis.xlabel[] == "Time (min)"
end

@testset "a value given wrong is refused in the call that gives it, as documented" begin
    @test_throws DimensionMismatch timeplot(1:3, [1.0, 2.0])
    @test_throws DimensionMismatch timeplot(1:2, ones(2, 2); groups=[1])
    @test_throws ArgumentError timeplot(1:2, ones(2, 2); groups=[0, 1])
    @test_throws ArgumentError timeplot(1:2, ones(2, 2); names=["one"])
    @test_throws ArgumentError timeplot(1:2, [1.0, 2.0]; quantity=:temperature)
    @test_throws ArgumentError timeplot(TIMEPLOT_RUN, Int[])
end
