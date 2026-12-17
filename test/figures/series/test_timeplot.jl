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
    @test legend_labels(figure) == ["/CORE on DIE (Tile 1)", "/CORE", "VDD"]
    @testset "in °C, over the run's times in ms, from its start" begin
        points = filter(point -> !isnan(point[1]), Makie.to_value(plot.points))
        @test extrema(point[1] for point in points) == (0.0f0, 3.0f0)
        @test first(points)[2] ≈ 45  # the initial 318.15 K
        @test all(30 < point[2] < 60 for point in points)  # from 45 °C, gently
    end
    @testset "a group takes one colour, whatever its Tiles" begin
        # The start and six Steps: Tile 1's line is points 1 to 8 with its break, /CORE's
        # four 9 to 40, VDD's four 41 to 72.
        colors = Makie.to_value(plot.point_colors)
        @test allunique(colors[[1, 9, 41]])
        @test all(==(colors[9]), colors[9:40]) && all(==(colors[41]), colors[41:72])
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
    @testset "the ninth group takes the style's ninth colour" begin
        nine = timeplot(1:3, reshape(1.0:27.0, 9, 3)).plot
        @test Makie.to_value(nine.point_colors)[33] == CalvanaPlots._group_colors()[9]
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
    placed = timeplot(figure[3, 1], [0.0, 120.0], [1.0, 2.0])
    @test placed.axis.xlabel[] == "Time (min)"
end

"""
    key_cell(axis) -> Makie.GridLayoutBase.GridContent

Return where the key a figure made for `axis` stands in the figure's layout.
"""
function key_cell(axis)
    return Makie.GridLayoutBase.gridcontent(
        Makie.GridLayoutBase.gridcontent(CalvanaPlots._legend_of(axis)).parent
    )
end

"""
    right_edge(block) -> Float32

Return the right edge of `block` once its figure is laid out.
"""
right_edge(block) = drawn_area(block).origin[1] + drawn_area(block).widths[1]

@testset "the legend stands to the right of the axis, in the axis's own cell" begin
    figure, axis, plot = timeplot(TIMEPLOT_RUN, 1)
    cell = key_cell(axis)
    @test cell.side isa Makie.Right
    @test cell.span == Makie.GridLayoutBase.gridcontent(axis).span
end

@testset "two panels side by side each keep their legend in their own cell" begin
    figure = Makie.Figure()
    left = timeplot(figure[1, 1], [0.0, 1.0], [1.0, 2.0])
    right = timeplot(figure[1, 2], [0.0, 1.0], [1.0, 2.0])
    laid_out(figure)
    @test right_edge(CalvanaPlots._legend_of(left.axis)) <= drawn_area(right.axis).origin[1]
end

@testset "beside an axis of the caller's, no legend, and what stands there stays" begin
    figure = Makie.Figure()
    mine, other = Makie.Axis(figure[1, 1]), Makie.Axis(figure[1, 2])
    timeplot!(mine, [0.0, 1.0], [1.0, 2.0])
    @test CalvanaPlots._legend_of(mine) === nothing
    @test !any(block -> block isa Makie.Legend, figure.content)
    @test Makie.GridLayoutBase.gridcontent(other).span.cols == 2:2
    @testset "beside the whole span of a cell spanning several columns" begin
        figure = Makie.Figure()
        wide = timeplot(figure[1, 1:2], [0.0, 1.0], [1.0, 2.0]).axis
        @test key_cell(wide).span.cols == 1:2
    end
end

@testset "a second timeplot in an axis keeps its unit, takes new colours, joins its legend" begin
    figure, axis, first_plot = timeplot([0.0, 7200.0], [1.0, 2.0]; names=["slow"])
    second = timeplot!(axis, [0.0, 0.001], [3.0, 4.0]; names=["fast"])
    @test axis.xlabel[] == "Time (h)"
    @test Makie.to_value(second.points)[2][1] ≈ 0.001 / 3600  # in hours, as the axis
    @test legend_labels(figure) == ["slow", "fast"]
    @test Makie.to_value(first_plot.point_colors)[1] !=
        Makie.to_value(second.point_colors)[1]
    @testset "a unit given on the second call that matches the axis's gives no warning" begin
        @test_logs timeplot!(axis, [0.0, 3600.0], [1.0, 2.0]; time_unit="h", legend=false)
    end
    @testset "a unit given on the second call is checked like any other" begin
        @test_throws "time_unit is 3" timeplot!(axis, [0.0, 1.0], [1.0, 2.0]; time_unit=3)
        @test_throws "no time unit named" timeplot!(
            axis, [0.0, 1.0], [1.0, 2.0]; time_unit="days"
        )
    end
    @testset "a unit given on the second call yields to the axis's, with a warning" begin
        third = @test_logs (:warn, r"drawing in h, not \"ms\"") timeplot!(
            axis, [0.0, 7200.0], [1.0, 2.0]; time_unit="ms"
        )
        @test Makie.to_value(third.points)[2][1] ≈ 2  # 7200 s in hours
    end
    @testset "a call past the style's limit by default keeps its groups out" begin
        timeplot!(axis, [0.0, 1.0], ones(11, 2))
        # Series 1 is the unnamed series drawn with legend=false above.
        @test legend_labels(figure) == ["slow", "fast", "Series 2"]
    end
end

@testset "a name can be any value, shown as text" begin
    figure, axis, plot = timeplot([0.0, 1.0], [1.0 2.0; 3.0 4.0]; names=[:a, 7])
    @test legend_labels(figure) == ["a", "7"]
end

@testset "a figure timeplot makes has its axis in its first cell, its key beside it" begin
    figure, axis, plot = timeplot([0.0, 1.0], [1.0, 2.0])
    @test Makie.GridLayoutBase.gridcontent(axis).parent === figure.layout
    @test Makie.GridLayoutBase.gridcontent(axis).span == Makie.GridLayoutBase.Span(1:1, 1:1)
    @test key_cell(axis).parent === figure.layout
end

@testset "each call decides whether the legend names its own groups" begin
    figure, axis, plot = timeplot([0.0, 1.0], [1.0, 2.0]; names=["off"], legend=false)
    @test legend_labels(figure) === nothing
    timeplot!(axis, [0.0, 1.0], [3.0, 4.0]; names=["on"])
    @test legend_labels(figure) == ["on"]
    @testset "unnamed groups are numbered across the axis, shown or not" begin
        figure, axis, plot = timeplot([0.0, 1.0], [1.0, 2.0]; legend=false)
        timeplot!(axis, [0.0, 1.0], [3.0, 4.0])
        @test legend_labels(figure) == ["Series 2"]
    end
    @test_throws "legend is 1" timeplot([0.0, 1.0], [1.0, 2.0]; legend=1)
end

@testset "another quantity gets a value axis on the right, a third is refused" begin
    power = CalvanaPlots.Quantity(:power; label="Power", unit="W")
    figure, axis, heat = timeplot(TIMEPLOT_RUN, 1)
    watts = timeplot!(axis, [0.0, 0.003], [1.0, 2.0]; quantity=power, names=["P"])
    right = only(
        block for block in figure.content if block isa Makie.Axis && block !== axis
    )
    @test watts in right.scene.plots && !(watts in axis.scene.plots)
    @test (right.yaxisposition[], right.ylabel[]) == (:right, "Power (W)")
    @test axis.ylabel[] == "Temperature (°C)"
    @test legend_labels(figure) == ["/CORE on DIE (Tile 1)", "P"]
    @testset "the two axes share their time, and the right one draws in the next colours" begin
        Makie.xlims!(axis, 0, 1)
        @test right.finallimits[].origin[1] ≈ 0 && right.finallimits[].widths[1] ≈ 1
        next = timeplot!(axis, [0.0, 0.003], [5.0, 6.0]; names=["later"])
        palette = CalvanaPlots._group_colors()
        @test Makie.RGBf(Makie.to_value(next.point_colors)[1]) == Makie.RGBf(palette[3])
    end
    @testset "the same quantity again joins its own axis" begin
        more = timeplot!(axis, [0.0, 0.003], [3.0, 4.0]; quantity=power, names=["P2"])
        @test more in right.scene.plots
        again = timeplot!(axis, TIMEPLOT_RUN, 2)
        @test again in axis.scene.plots
    end
    @testset "values with no quantity are drawn as given, on the left" begin
        plain = timeplot!(axis, [0.0, 0.003], [50.0, 60.0]; names=["plain"])
        @test plain in axis.scene.plots
    end
    @testset "a third quantity needs an axis of its own" begin
        frequency = CalvanaPlots.Quantity(:frequency; unit="Hz")
        message = "an axis shows two quantities at most, Temperature on the left and Power"
        @test_throws message timeplot!(axis, [0.0, 0.003], [1.0, 2.0]; quantity=frequency)
    end
    @testset "a call refused leaves no axis behind" begin
        figure, axis, plot = timeplot(TIMEPLOT_RUN, 1)
        @test_throws DimensionMismatch timeplot!(axis, [0.0, 1.0], [1.0]; quantity=power)
        @test count(block -> block isa Makie.Axis, figure.content) == 1
    end
    @testset "the axis's quantity is its first plot's that has one" begin
        figure, axis, plain = timeplot([0.0, 0.003], [1.0, 2.0])
        timeplot!(axis, TIMEPLOT_RUN, 1)
        timeplot!(axis, [0.0, 0.003], [1.0, 2.0]; quantity=power)
        @test count(block -> block isa Makie.Axis, figure.content) == 2
    end
end

@testset "a figure works in one system of units, in and out" begin
    celsius = timeplot([0.0, 0.003], [45.0, 55.0]; quantity=CalvanaPlots.TEMPERATURE)
    # Numbers were taken in K and converted: 45 was drawn as -228.15 °C.
    @test Makie.to_value(celsius.plot.points)[1][2] ≈ 45
    figure, axis, kelvin = timeplot(TIMEPLOT_RUN, 1; units=:engine)
    @test axis.ylabel[] == "Temperature (K)"
    @test Makie.to_value(kelvin.points)[1][2] ≈ 318.15
    @testset "joining the axis, units left out are the axis's" begin
        # It took the plot's units, °C, and a second value axis.
        joined = timeplot!(axis, TIMEPLOT_RUN, 1)
        @test joined.units[] === :engine
        @test Makie.to_value(joined.points)[1][2] ≈ 318.15
        numbers = timeplot!(
            axis, [0.0, 0.003], [300.0, 310.0]; quantity=CalvanaPlots.TEMPERATURE
        )
        @test numbers.units[] === :engine
        @test count(block -> block isa Makie.Axis, figure.content) == 1
    end
    @testset "the same quantity in other units, named, takes the second value axis" begin
        timeplot!(axis, TIMEPLOT_RUN, 1; units=:plot)
        right = only(b for b in figure.content if b isa Makie.Axis && b !== axis)
        @test right.ylabel[] == "Temperature (°C)"
    end
    @test_throws "units is :kelvin" timeplot([0.0, 1.0], [1.0, 2.0]; units=:kelvin)
end

@testset "a time unit given is the axis's" begin
    figure, axis, plot = timeplot([0.0, 0.002], [1.0, 2.0]; time_unit="µs")
    @test axis.xlabel[] == "Time (µs)"
    @test Makie.to_value(plot.points)[2][1] ≈ 2000
    @test timeplot([0.0, 0.002], [1.0, 2.0]; time_unit="ms").axis.xlabel[] == "Time (ms)"
    @test timeplot([0.0, 0.002], [1.0, 2.0]; time_unit="us").axis.xlabel[] == "Time (µs)"
    @test_throws "time_unit is :ms" timeplot([0.0, 1.0], [1.0, 2.0]; time_unit=:ms)
    @test_throws "time_unit is 3" timeplot([0.0, 1.0], [1.0, 2.0]; time_unit=3)
end

@testset "a second call's groups take the next colours, and the legend shows them" begin
    figure, axis, first_plot = timeplot([0.0, 1.0], [1.0 2.0; 3.0 4.0])  # two groups
    second = timeplot!(axis, [0.0, 1.0], [5.0, 6.0])
    palette = CalvanaPlots._group_colors()
    @test Makie.RGBf(Makie.to_value(second.point_colors)[1]) == Makie.RGBf(palette[3])
    @test legend_labels(figure) == ["Series 1", "Series 2", "Series 3"]
    legend = only(filter(block -> block isa Makie.Legend, figure.content))
    swatches = [entry.elements[1] for entry in only(legend.entrygroups[])[2]]
    @test Makie.RGBf(swatches[3].linecolor[]) == Makie.RGBf(palette[3])
    @test all(swatch.linewidth[] == 2 for swatch in swatches)
end

@testset "a value given wrong is refused in the call that gives it, as documented" begin
    @test_throws DimensionMismatch timeplot(1:3, [1.0, 2.0])
    @test_throws DimensionMismatch timeplot(1:2, ones(2, 2); groups=[1])
    @test_throws ArgumentError timeplot(1:2, ones(2, 2); groups=[0, 1])
    @test_throws ArgumentError timeplot(1:2, ones(2, 2); names=["one"])
    @test_throws ArgumentError timeplot(1:2, [1.0, 2.0]; quantity=:temperature)
    @test_throws ArgumentError timeplot(TIMEPLOT_RUN, Int[])
    @test_throws ArgumentError timeplot(TIMEPLOT_RUN, 99)
    @test_throws ArgumentError timeplot([0.0, 1.0], [1.0, 2.0]; time_unit="days")
    @testset "a time not finite, in a short series and in a long one alike" begin
        @test_throws ArgumentError timeplot([0.0, NaN], [1.0, 2.0])
        long = collect(1.0:(4 * CalvanaPlots._STYLE.columns + 10))
        long[end] = Inf
        @test_throws ArgumentError timeplot(long, ones(length(long)))
    end
end
