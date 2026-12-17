# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

const SWEEP_SETTINGS = [0.5, 1.0, 2.0, 4.0]
const SWEEP_PEAKS = [118.0 101.0; 104.0 92.0; 91.0 83.5; 81.5 76.5]

"""
    sweep_lines(plot)

Return the points of each group's line, in drawing order.
"""
sweep_lines(plot) = [child[1][] for child in plot.plots if child isa Makie.ScatterLines]

"""
    texts(plot)

Return every text the plot writes, in drawing order.
"""
function texts(plot)
    return reduce(
        vcat,
        [string.(child.text[]) for child in plot.plots if child isa Makie.Text];
        init=String[],
    )
end

legends(figure) = count(block -> block isa Makie.Legend, figure.content)

@testset "sweepplot: a line per group, its runs in order of setting" begin
    order = [3, 1, 4, 2]
    (; plot) = sweepplot(SWEEP_SETTINGS[order], SWEEP_PEAKS[order, :])
    lines = sweep_lines(plot)
    @test length(lines) == 2
    @test [point[1] for point in lines[1]] == SWEEP_SETTINGS
    @test [point[2] for point in lines[2]] == SWEEP_PEAKS[:, 2]
end

@testset "sweepplot: a vector of answers is one group" begin
    (; plot) = sweepplot(SWEEP_SETTINGS, SWEEP_PEAKS[:, 1])
    @test length(sweep_lines(plot)) == 1
end

@testset "sweepplot: a run with no answer is stepped over by its group's line" begin
    answers = copy(SWEEP_PEAKS)
    answers[2, 1] = NaN
    lines = sweep_lines(sweepplot(SWEEP_SETTINGS, answers).plot)
    @test [point[1] for point in lines[1]] == [0.5, 2.0, 4.0]
    @test length(lines[2]) == 4
end

@testset "sweepplot: limits by name or pattern, as rankplot takes them" begin
    limits = Dict("/GPU" => (peak=95,), "/C*" => (peak=90,))
    (; plot) = sweepplot(
        SWEEP_SETTINGS,
        SWEEP_PEAKS;
        names=["/GPU", "/CPU"],
        limits,
        quantity=CalvanaPlots.TEMPERATURE,
    )
    @test plot.crossings[][1] ≈ [1 + 9 / 13]
    @test plot.crossings[][2] ≈ [1 + 2 / 8.5]
    @test ["limit 95 °C", "limit 90 °C"] ⊆ texts(plot)
end

@testset "sweepplot: a limit shared by several groups is written once" begin
    (; plot) = sweepplot(
        SWEEP_SETTINGS, SWEEP_PEAKS; names=["/GPU", "/CPU"], limits=Dict("*" => (peak=95,))
    )
    @test count(==("limit 95"), texts(plot)) == 1
end

@testset "sweepplot: the limit applies only to the answer it names" begin
    (; plot) = sweepplot(
        SWEEP_SETTINGS,
        SWEEP_PEAKS;
        names=["/GPU", "/CPU"],
        answer=:average,
        limits=Dict("*" => (average=95,)),
    )
    @test !isempty(first(plot.crossings[]))
    (; plot) = @test_logs (:warn,) sweepplot(
        SWEEP_SETTINGS,
        SWEEP_PEAKS;
        names=["/GPU", "/CPU"],
        limits=Dict("*" => (average=95,)),
    )
    @test all(isempty, plot.crossings[])
end

@testset "sweepplot: a crossing is a hollow dot on the limit, a line down, a setting" begin
    (; axis, plot) = sweepplot(
        SWEEP_SETTINGS, SWEEP_PEAKS[:, 1]; limits=Dict("*" => (peak=95,))
    )
    x = only(only(plot.crossings[]))
    dots = [child for child in plot.plots if child isa Makie.Scatter]
    @test any(dot -> Makie.Point2f(x, 95) in dot[1][], dots)
    drops = only(child for child in plot.plots if child isa Makie.LineSegments)
    @test drops[1][] ≈ [Makie.Point2f(x, 95), Makie.Point2f(x, plot.sweep_bottom[])]
    @test "1.69" in texts(plot)
    @test axis.limits[][2][1] == plot.sweep_bottom[]  # the line reaches the axis's bottom
end

@testset "sweepplot: the axes are labelled by the setting and the quantity" begin
    (; axis) = sweepplot(
        SWEEP_SETTINGS,
        SWEEP_PEAKS;
        label="Sink heat transfer (W/K)",
        quantity=CalvanaPlots.TEMPERATURE,
    )
    @test axis.xlabel[] == "Sink heat transfer (W/K)"
    @test axis.ylabel[] == "Temperature (°C)"
    @testset "in the engine's units, the answers' axis in the engine's unit" begin
        (; axis) = sweepplot(
            [1.0, 2.0], [300.0, 310.0]; quantity=CalvanaPlots.TEMPERATURE, units=:engine
        )
        @test axis.ylabel[] == "Temperature (K)"
    end
end

@testset "sweepplot: a crossing's setting has its level quantity's unit and digits" begin
    limits = Dict("*" => (peak=95,))
    fan = CalvanaPlots.Quantity(:fan_speed; unit="rpm")
    # It was written as a plain number, 1.69, whatever the setting was.
    (; axis, plot) = sweepplot(
        SWEEP_SETTINGS .* 1000, SWEEP_PEAKS[:, 1]; limits, level_quantity=fan
    )
    @test "1690 rpm" in texts(plot)
    @test axis.xlabel[] == "Fan speed (rpm)"
    @testset "a prefixed quantity takes its prefix, then its digits" begin
        (; plot) = sweepplot(
            SWEEP_SETTINGS ./ 10,
            SWEEP_PEAKS[:, 1];
            limits,
            level_quantity=CalvanaPlots.POWER,
        )
        @test "170 mW" in texts(plot)
    end
    @testset "in the engine's units, the level's unit is the engine's" begin
        (; axis) = sweepplot(
            [300.0, 320.0],
            [80.0, 100.0];
            level_quantity=CalvanaPlots.TEMPERATURE,
            units=:engine,
        )
        @test axis.xlabel[] == "Temperature (K)"
    end
    @testset "a label given wins over the level quantity's" begin
        (; axis) = sweepplot(SWEEP_SETTINGS, SWEEP_PEAKS; label="Fan", level_quantity=fan)
        @test axis.xlabel[] == "Fan"
    end
    @testset "a level quantity that is not a Quantity is refused, by its keyword" begin
        # It was named "quantity", whichever of the two keywords was given.
        message = "ArgumentError: level_quantity is :rpm; expected a Quantity"
        @test_throws message sweepplot(SWEEP_SETTINGS, SWEEP_PEAKS; level_quantity=:rpm)
        axis = Makie.Axis(Makie.Figure()[1, 1])
        @test_throws message sweepplot!(
            axis, SWEEP_SETTINGS, SWEEP_PEAKS; level_quantity=:rpm
        )
        @test_throws "ArgumentError: quantity is :K" sweepplot(
            SWEEP_SETTINGS, SWEEP_PEAKS; quantity=:K
        )
    end
end

@testset "sweepplot: a legend where the groups are named and few, or as `legend` says" begin
    named = ["/GPU", "/CPU"]
    @test legends(sweepplot(SWEEP_SETTINGS, SWEEP_PEAKS; names=named).figure) == 1
    @test legends(sweepplot(SWEEP_SETTINGS, SWEEP_PEAKS).figure) == 0
    @test legends(sweepplot(SWEEP_SETTINGS, SWEEP_PEAKS; legend=true).figure) == 1
    @test legends(
        sweepplot(SWEEP_SETTINGS, SWEEP_PEAKS; names=named, legend=false).figure
    ) == 0
    many = repeat(SWEEP_PEAKS[:, 1], 1, 11)
    @test legends(sweepplot(SWEEP_SETTINGS, many; names=string.(1:11)).figure) == 0
end

@testset "sweepplot refuses answers, names or a quantity that do not fit" begin
    @test_throws DimensionMismatch sweepplot(SWEEP_SETTINGS[1:3], SWEEP_PEAKS)
    @test_throws DimensionMismatch sweepplot(SWEEP_SETTINGS, SWEEP_PEAKS; names=["/GPU"])
    @test_throws ArgumentError sweepplot(SWEEP_SETTINGS, SWEEP_PEAKS; quantity=:K)
    @test_throws "expected a Dict" sweepplot(SWEEP_SETTINGS, SWEEP_PEAKS; limits=95)
end

@testset "sweepplot draws into a position and into an axis" begin
    figure = Makie.Figure()
    (; axis, plot) = sweepplot(figure[1, 1], SWEEP_SETTINGS, SWEEP_PEAKS)
    @test plot isa CalvanaPlots.SweepPlot
    @test sweepplot!(axis, SWEEP_SETTINGS, SWEEP_PEAKS) isa CalvanaPlots.SweepPlot
end

@testset "sweepplot: a run with no setting is not drawn" begin
    lines = sweep_lines(sweepplot([1.0, NaN, 2.0, 4.0], SWEEP_PEAKS).plot)
    @test [point[1] for point in lines[1]] == [1.0, 2.0, 4.0]
end

@testset "sweepplot: a group with no limit has no limit line or text" begin
    (; plot) = @test_logs sweepplot(
        SWEEP_SETTINGS,
        SWEEP_PEAKS;
        names=["/GPU", "/CPU"],
        limits=Dict("/GPU" => (peak=95,)),
    )
    @test !any(startswith("limit NaN"), texts(plot))
    @test only(child for child in plot.plots if child isa Makie.HLines)[1][] == [95.0]
end

@testset "sweepplot: the limits are written at the largest setting, of any sign" begin
    # With settings all below zero, the label went to zero and stretched the axis there.
    for settings in (SWEEP_SETTINGS, -reverse(SWEEP_SETTINGS))
        (; plot) = sweepplot(settings, SWEEP_PEAKS[:, 1]; limits=Dict("*" => (peak=95,)))
        label = only(
            child for child in plot.plots if
            child isa Makie.Text && "limit 95" in string.(child.text[])
        )
        @test label[1][] == [Makie.Point2f(maximum(settings), 95)]
    end
end

@testset "sweepplot: the dotted lines go below every answer and every limit" begin
    @test sweepplot(SWEEP_SETTINGS, SWEEP_PEAKS).plot.sweep_bottom[] < minimum(SWEEP_PEAKS)
    low = sweepplot(SWEEP_SETTINGS, SWEEP_PEAKS; limits=Dict("*" => (peak=70,)))
    @test low.plot.sweep_bottom[] < 70
end

@testset "sweepplot: a crossing's marks, in its group's colour" begin
    (; plot) = sweepplot(
        SWEEP_SETTINGS, SWEEP_PEAKS; limits=Dict("*" => (peak=95,)), crossing_markersize=20
    )
    palette = CalvanaPlots._group_colors()
    dots = [
        child for child in plot.plots if child isa Makie.Scatter && length(child[1][]) == 1
    ]
    @test [dot.strokecolor[] for dot in dots] == palette[1:2]
    @test all(dot -> dot.color[] == Makie.to_color(:white), dots)
    @test all(dot -> all(==(20), dot.markersize[]), dots)
    drops = [child for child in plot.plots if child isa Makie.LineSegments]
    @test [drop.color[] for drop in drops] == palette[1:2]
    x = first(first(plot.crossings[]))
    written = only(
        child for child in plot.plots if child isa Makie.Text && child.text[] == ["1.69"]
    )
    @test written[1][] == [Makie.Point2f(x, plot.sweep_bottom[])]
    limit = only(child for child in plot.plots if child isa Makie.HLines)
    @test limit.linestyle[] == CalvanaPlots._STYLE.limit_linestyle
end

@testset "sweepplot: a legend of up to the style's entries, naming groups in order" begin
    most = CalvanaPlots._STYLE.legend_max_entries
    answers = repeat(SWEEP_PEAKS[:, 1], 1, most)
    @test legends(sweepplot(SWEEP_SETTINGS, answers; names=string.(1:most)).figure) == 1
    figure = sweepplot(SWEEP_SETTINGS, SWEEP_PEAKS; names=["/GPU", "/CPU"]).figure
    legend = only(block for block in figure.content if block isa Makie.Legend)
    @test [entry.label[] for entry in only(legend.entrygroups[])[2]] == ["/GPU", "/CPU"]
end

@testset "sweepplot refuses too many names and too few runs of answers" begin
    @test_throws DimensionMismatch sweepplot(
        SWEEP_SETTINGS, SWEEP_PEAKS; names=["a", "b", "c"]
    )
    @test_throws DimensionMismatch sweepplot(SWEEP_SETTINGS, SWEEP_PEAKS[1:3, :])
end

@testset "sweepplot: on a logarithmic axis the crossing lies on the line drawn" begin
    # The setting was estimated on a straight line in the setting, off the line drawn.
    (; plot) = sweepplot(
        [1.0, 2.0], [104.0, 91.0]; limits=Dict("*" => (peak=95,)), axis=(xscale=log10,)
    )
    @test only(only(plot.crossings[])) ≈ exp10(9 / 13 * log10(2.0))
    (; plot) = sweepplot([1.0, 2.0], [104.0, 91.0]; limits=Dict("*" => (peak=95,)))
    @test only(only(plot.crossings[])) ≈ 1 + 9 / 13
end

@testset "sweepplot: names as a tuple; one name alone is refused" begin
    # A tuple failed with a MethodError naming an internal function.
    (; plot) = sweepplot(SWEEP_SETTINGS, SWEEP_PEAKS; names=("/GPU", "/CPU"), legend=true)
    @test length(sweep_lines(plot)) == 2
    @test_throws "a single name" sweepplot(SWEEP_SETTINGS, SWEEP_PEAKS[:, 1]; names="/GPU")
end
