# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

include(joinpath(@__DIR__, "..", "..", "run_fixture.jl"))

const RANK_NAMES = ["GPU", "HBM0", "IO"]
const RANK_VALUES = [71.0 92.0; 80.5 84.0; 48.0 55.0]  # average and peak
const RANK_LIMITS = Dict(
    "GPU" => (peak=95, average=85), "HBM*" => (peak=85,), "IO" => (peak=90, average=80)
)

scatters(plot) = filter(child -> child isa Makie.Scatter, plot.plots)

"""
    drawn_marker(marker)

Return `marker` as Makie stores a marker once drawn, to compare with a plot's.
"""
function drawn_marker(marker)
    axis = Makie.Axis(Makie.Figure()[1, 1])
    reference = Makie.scatter!(axis, [Makie.Point2f(0, 0)]; marker)
    return Makie.to_value(reference.marker)
end

"""
    drawn_linestyle(style) -> Makie.Linestyle

Return `style` as Makie stores a line style once drawn, to compare with a plot's.
"""
function drawn_linestyle(style)
    axis = Makie.Axis(Makie.Figure()[1, 1])
    reference = Makie.linesegments!(
        axis, [Makie.Point2f(0, 0), Makie.Point2f(1, 1)]; linestyle=style
    )
    return Makie.to_value(reference.linestyle)
end

@testset "rows ranked by margin, the names on the left" begin
    figure, axis, plot = rankplot(
        RANK_NAMES, RANK_VALUES; dots=[:average, :peak], limits=RANK_LIMITS
    )
    @test plot.order[] == [2, 1, 3]
    @test axis.yticks[] == ([2.0, 3.0, 1.0], RANK_NAMES)
    @testset "each dot's marker, filled or hollow, from the style" begin
        average, peak = scatters(plot)[1:2]
        hollow = Makie.to_color(CalvanaPlots._STYLE.rankplot.hollow_fill)
        @test Makie.to_value(average.color) == hollow
        @test Makie.to_value(average.strokewidth) > 0
        @test Makie.to_value(average.strokecolor) == first(CalvanaPlots._group_colors())
        @test Makie.to_value(peak.color) == first(CalvanaPlots._group_colors())
        @test Makie.to_value(peak.strokewidth) == 0
    end
    @testset "each limit a dotted mark, topped by its dot's marker" begin
        marks = filter(child -> child isa Makie.LineSegments, plot.plots)[2:end]
        @test all(mark -> Makie.to_value(mark.linestyle) == drawn_linestyle(:dot), marks)
        @test length(scatters(plot)) == 4  # two dots, two limits' markers
        limit_color = Makie.to_color(CalvanaPlots._STYLE.limit_color)
        @test all(mark -> Makie.to_color(Makie.to_value(mark.color)) == limit_color, marks)
        half = CalvanaPlots._STYLE.rankplot.limit_height
        positions, limits = plot.positions[], plot.limits[]
        average_mark = Makie.to_value(first(marks).arg1)
        @test average_mark[1:2] ≈ [
            Makie.Point2f(85, positions[1] - half), Makie.Point2f(85, positions[1] + half)
        ]
        average_top, peak_top = scatters(plot)[3:4]
        @test Makie.to_value(average_top.strokewidth) ≈
            CalvanaPlots._STYLE.rankplot.limit_strokewidth
        @test all(
            ≈(CalvanaPlots._STYLE.rankplot.limit_markersize),
            Makie.to_value(peak_top.markersize),
        )
        @test Makie.to_value(average_top.arg1)[1] ≈
            Makie.Point2f(limits[1, 1], positions[1] + half)
        @test Makie.to_value(average_top.color) ==
            Makie.to_color(CalvanaPlots._STYLE.rankplot.hollow_fill)
        @test Makie.to_value(average_top.strokewidth) > 0
        @test Makie.to_value(peak_top.color) == limit_color
    end
    @testset "dots joined from their least to their greatest" begin
        join = first(filter(child -> child isa Makie.LineSegments, plot.plots))
        @test Makie.to_value(join.arg1)[1:2] ≈ [
            Makie.Point2f(71, plot.positions[][1]), Makie.Point2f(92, plot.positions[][1])
        ]
    end
    @testset "a legend of the dots and the limits" begin
        legend = only(filter(block -> block isa Makie.Legend, figure.content))
        labels = [entry.label[] for entry in legend.entrygroups[][1][2]]
        @test labels == ["average", "peak", "average limit", "peak limit"]
    end
end

@testset "a row with one dot has no join, and a limit marks only its dot" begin
    plot = rankplot(
        RANK_NAMES,
        [NaN 5.0; 1.0 2.0; 3.0 4.0];
        dots=[:average, :peak],
        limits=Dict("GPU" => (peak=95,)),
    ).plot
    join = first(filter(child -> child isa Makie.LineSegments, plot.plots))
    @test length(Makie.to_value(join.arg1)) == 4
    figure = rankplot(
        RANK_NAMES,
        RANK_VALUES;
        dots=[:average, :peak],
        limits=Dict("GPU" => (peak=95,)),
    ).figure
    legend = only(filter(block -> block isa Makie.Legend, figure.content))
    labels = [entry.label[] for entry in legend.entrygroups[][1][2]]
    @test labels == ["average", "peak", "peak limit"]
end

@testset "a limit takes its dot's marker, and other dots markers of their own" begin
    plot = rankplot(
        RANK_NAMES,
        RANK_VALUES;
        dots=[:average, :last],
        limits=Dict("GPU" => (last=95,)),
    ).plot
    @test Makie.to_value(scatters(plot)[3].marker) == drawn_marker(:diamond)
    custom = rankplot(RANK_NAMES, RANK_VALUES; dots=[:p50, :p95]).plot
    markers = [Makie.to_value(scatter.marker) for scatter in scatters(custom)]
    @test markers[1] !== markers[2]
    @testset "a dot of another name never looks like a dot of the style's" begin
        looks(dots) = [CalvanaPlots._rank_dot_look(dot, dots) for dot in dots]
        @test allunique(looks([:peak, :p95]))
        @test allunique(looks([:average, :last, :a, :b]))
        # The average's circle is hollow, so a filled circle is still a look of its own.
        @test looks([:average, :p50, :p95]) == [
            (; marker=:circle, filled=false),
            (; marker=:circle, filled=true),
            (; marker=:rect, filled=true),
        ]
        @test [look.marker for look in looks([:peak, :p50])] == [:circle, :rect]
    end
end

@testset "with no limits, the worst first, or the order given" begin
    @test rankplot(RANK_NAMES, [3.0, 9.0, 5.0]).plot.order[] == [1, 2, 3]
    margin = rankplot(RANK_NAMES, [3.0, 9.0, 5.0]; quantity=CalvanaPlots.MARGIN).plot
    @test margin.order[] == [1, 3, 2]
    hotter = CalvanaPlots.Quantity(:t; label="T", unit="°C", worse=:higher)
    plot = rankplot(RANK_NAMES, RANK_VALUES; dots=[:average, :peak], quantity=hotter).plot
    @test plot.order[] == [1, 2, 3]
    @test rankplot(RANK_NAMES, RANK_VALUES; dots=[:average, :peak]).plot.order[] ==
        [1, 2, 3]
    given = rankplot(RANK_NAMES, RANK_VALUES; dots=[:average, :peak], sort=:average).plot
    @test given.order[] == [2, 1, 3]
end

@testset "one dot a row, from a vector" begin
    plot = rankplot(RANK_NAMES, [3.0, 9.0, 5.0]; sort=:value1).plot
    @test plot.dots[] == [:value1]
    @test plot.order[] == [2, 3, 1]
end

@testset "values and dots of the wrong shape are refused" begin
    @test_throws DimensionMismatch rankplot(RANK_NAMES, [1.0, 2.0])
    @test_throws DimensionMismatch rankplot(RANK_NAMES, RANK_VALUES; dots=[:peak])
    @test_throws ArgumentError rankplot(RANK_NAMES, RANK_VALUES; quantity=:temperature)
end

@testset "a second ranking is drawn on the first's rows, as a run compared against" begin
    figure, axis, first_ranking = rankplot(
        RANK_NAMES, RANK_VALUES; dots=[:average, :peak], limits=RANK_LIMITS
    )
    compared = rankplot!(
        axis, ["IO", "GPU"], [45.0 50.0; 70.0 88.0]; dots=[:average, :peak]
    )
    @test compared.compared[]
    dodge = CalvanaPlots._STYLE.rankplot.compared_dodge
    @test compared.positions[] ≈ [1.0, 2.0] .- dodge  # just below IO's row and the GPU's
    @testset "a third run further below than the second" begin
        third = rankplot!(axis, ["GPU"], [69.0 87.0]; dots=[:average, :peak])
        @test third.positions[] ≈ [2.0 - 2dodge]
    end
    @testset "the limits and the order given to a compared run are not used" begin
        @test_logs (:warn, r"not used") rankplot!(
            axis, ["GPU"], [69.0 87.0]; dots=[:average, :peak], sort=:peak
        )
        @test_logs (:warn, r"not used") rankplot!(
            axis, ["GPU"], [69.0 87.0]; dots=[:average, :peak], limits=RANK_LIMITS
        )
    end
    join = first(filter(child -> child isa Makie.LineSegments, compared.plots))
    @test Makie.to_value(join.linestyle) ==
        drawn_linestyle(CalvanaPlots._STYLE.compared_linestyle)
    @test Makie.to_color(Makie.to_value(join.color)).alpha ≈
        CalvanaPlots._STYLE.compared_alpha
    @test Makie.to_value(scatters(compared)[2].color).alpha ≈
        CalvanaPlots._STYLE.compared_alpha
    @testset "the legend names the run compared against" begin
        legend = CalvanaPlots._legend_of(axis)
        @test "previous run" in [entry.label[] for entry in legend.entrygroups[][1][2]]
        rankplot!(
            axis, ["GPU"], [69.0 87.0]; dots=[:average, :peak], label="before the fix"
        )
        legend = CalvanaPlots._legend_of(axis)
        entries = legend.entrygroups[][1][2]
        @test last([entry.label[] for entry in entries]) == "before the fix"
        @test count(block -> block isa Makie.Legend, figure.content) == 1
        compared_line = first(last(entries).elements)
        @test Makie.to_color(Makie.to_value(compared_line.linecolor)).alpha ≈
            CalvanaPlots._STYLE.compared_alpha
        @test Makie.to_value(compared_line.linestyle) ==
            CalvanaPlots._STYLE.compared_linestyle
    end
    @testset "the legend keeps the first ranking's dots" begin
        rankplot!(axis, ["GPU"], [69.0 87.0]; dots=[:p50, :p95])
        labels = [
            entry.label[] for entry in CalvanaPlots._legend_of(axis).entrygroups[][1][2]
        ]
        # The first ranking's dots and limits, then each run compared against, once, in the
        # order drawn above: four unnamed, the one named, and this one.
        @test labels == [
            "average",
            "peak",
            "average limit",
            "peak limit",
            "previous run",
            "previous run",
            "previous run",
            "previous run",
            "before the fix",
            "previous run",
        ]
    end
    @testset "a row the first does not have is left out, with a warning" begin
        @test_logs (:warn, r"NPU") rankplot!(
            axis, ["NPU"], [60.0 70.0]; dots=[:average, :peak]
        )
    end
end

@testset "drawn into an axis of the caller's, no legend, a compared run included" begin
    figure = Makie.Figure()
    axis = Makie.Axis(figure[1, 1])
    rankplot!(axis, RANK_NAMES, RANK_VALUES; dots=[:average, :peak])
    rankplot!(axis, ["GPU"], [69.0 87.0]; dots=[:average, :peak])
    @test CalvanaPlots._legend_of(axis) === nothing
    @test !any(block -> block isa Makie.Legend, figure.content)
end

@testset "from a run, its groups' dots, in the unit shown" begin
    (; run) = two_node_run()
    figure, axis, plot = rankplot(run; limits=Dict("/SOC/*" => (peak=46.0,)))
    @test sort(plot.names[]) == ["CACHE", "CORE"]
    @test axis.xlabel[] == "Temperature (°C)"
    @test all(value -> 40 < value < 50, plot.values[])  # °C, not K
    @test plot.dots[] == [:average, :peak]
    @test_throws "not :median" rankplot(run; dots=[:median])
    @test size(rankplot(run; dots=[:last]).plot.values[], 2) == 1
    @test_throws ArgumentError rankplot(run; quantity=:temperature)
    @test_throws ArgumentError rankplot(run; quantity=nothing)
    @test rankplot(run; axis=(xlabel="mine",)).axis.xlabel[] == "mine"
end

@testset "in the engine's units, the axis titled in the engine's unit" begin
    (; axis) = rankplot(["a"], [300.0]; quantity=CalvanaPlots.TEMPERATURE, units=:engine)
    @test axis.xlabel[] == "Temperature (K)"
end

@testset "a reference, one dotted line across the rows, named in the legend" begin
    figure, axis, plot = rankplot(
        RANK_NAMES,
        RANK_VALUES;
        dots=[:average, :peak],
        reference=80.0,
        reference_label="ambient",
    )
    line = only(filter(child -> child isa Makie.VLines, plot.plots))
    @test Makie.to_value(line.arg1) == [80.0]
    @test Makie.to_value(line.linestyle) == CalvanaPlots._STYLE.reference_linestyle
    @test Makie.to_color(Makie.to_value(line.color)) == first(CalvanaPlots._group_colors())
    legend = only(filter(block -> block isa Makie.Legend, figure.content))
    entries = legend.entrygroups[][1][2]
    @test last([entry.label[] for entry in entries]) == "ambient"
    @test Makie.to_value(first(last(entries).elements).linestyle) ==
        CalvanaPlots._STYLE.reference_linestyle
    @testset "named \"reference\" where no name is given" begin
        named = rankplot(RANK_NAMES, RANK_VALUES; dots=[:average, :peak], reference=80.0)
        named_entries = CalvanaPlots._legend_of(named.axis).entrygroups[][1][2]
        @test last(named_entries).label[] == "reference"
    end
    @testset "none where none is given" begin
        plain = rankplot(RANK_NAMES, RANK_VALUES; dots=[:average, :peak]).plot
        @test !any(child -> child isa Makie.VLines, plain.plots)
    end
    @testset "a run compared against draws none" begin
        compared = rankplot!(
            axis, ["GPU"], [69.0 87.0]; dots=[:average, :peak], reference=70.0
        )
        @test !any(child -> child isa Makie.VLines, compared.plots)
    end
end

@testset "the dots low and high take the style's colours, the line the ranking's" begin
    figure, axis, plot = rankplot(RANK_NAMES, RANK_VALUES; dots=[:low, :high])
    low, high = scatters(plot)
    @test Makie.to_value(low.color) == Makie.to_color("#0072B2")
    @test Makie.to_value(high.color) == Makie.to_color("#D55E00")
    join = first(filter(child -> child isa Makie.LineSegments, plot.plots))
    @test Makie.to_color(Makie.to_value(join.color)) == first(CalvanaPlots._group_colors())
    legend = only(filter(block -> block isa Makie.Legend, figure.content))
    markers = [entry.elements[1] for entry in legend.entrygroups[][1][2]]
    drawn = [Makie.to_color(Makie.to_value(marker.markercolor)) for marker in markers]
    @test drawn == [Makie.to_color("#0072B2"), Makie.to_color("#D55E00")]
    @testset "translucent, for a run compared against" begin
        compared = rankplot!(axis, ["GPU"], [69.0 87.0]; dots=[:low, :high])
        @test Makie.to_value(scatters(compared)[1].color) ≈
            CalvanaPlots._faint(Makie.to_color("#0072B2"))
    end
end

@testset "drawn into a cell of a figure, with its legend beside it" begin
    figure = Makie.Figure()
    axis, plot = rankplot(figure[1, 2], RANK_NAMES, RANK_VALUES; dots=[:average, :peak])
    @test plot.order[] == [1, 2, 3]
    @test CalvanaPlots._legend_of(axis) !== nothing
end

@testset "the legend follows legend=, as every figure's does" begin
    hidden = rankplot(["a", "b"], [1.0 2.0; 3.0 4.0]; legend=false).axis
    @test CalvanaPlots._legend_of(hidden) === nothing
    @test_throws "legend is :yes; expected true, false or nothing" rankplot(
        ["a"], [1.0]; legend=:yes
    )
    axis = Makie.Axis(Makie.Figure()[1, 1])
    @test_throws "legend is :yes; expected true, false or nothing" rankplot!(
        axis, ["a"], [1.0]; legend=:yes
    )
    @testset "past the style's limit, left out, or below the axis when asked for" begin
        count = CalvanaPlots._STYLE.legend_max_entries + 1
        values = reshape(collect(1.0:count), 1, count)
        dots = [Symbol("p", k) for k in 1:count]
        @test CalvanaPlots._legend_of(rankplot(["a"], values; dots).axis) === nothing
        asked = rankplot(["a"], values; dots, legend=true).axis
        @test CalvanaPlots._legend_of(asked).orientation[] == :horizontal
    end
end
