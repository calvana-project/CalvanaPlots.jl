# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

const PARETO_SPEEDS = [1.00, 1.10, 1.22, 1.05, 1.15, 1.30]
const PARETO_PEAKS = [78.0, 83.0, 91.0, 85.0, 80.0, 99.0]
const PARETO_NAMES = ["A1", "A2", "A3", "B1", "C2", "B3"]

"""
    children(plot, type)

Return the plot's children of `type`, in drawing order.
"""
children(plot, type) = [child for child in plot.plots if child isa type]

"""
    texts(plot)

Return every text the plot writes, in drawing order.
"""
function texts(plot)
    return reduce(
        vcat, [string.(child.text[]) for child in children(plot, Makie.Text)]; init=String[]
    )
end

function draw(; kwargs...)
    return paretoplot(
        PARETO_SPEEDS,
        PARETO_PEAKS;
        names=PARETO_NAMES,
        cost_quantity=CalvanaPlots.TEMPERATURE,
        kwargs...,
    )
end

@testset "paretoplot: the front, joined straight, named" begin
    (; plot) = draw()
    @test plot.front_runs[] == [1, 5, 3, 6]
    line = only(children(plot, Makie.Lines))
    @test line[1][] ==
        [Makie.Point2f(PARETO_SPEEDS[k], PARETO_PEAKS[k]) for k in [1, 5, 3, 6]]
    @test ["A1", "C2", "A3", "B3"] ⊆ texts(plot)
    @test !("A2" in texts(plot)) && !("B1" in texts(plot))  # off the front, named on hover
    blue = Makie.to_color(first(CalvanaPlots._group_colors()))
    marked = only(dot for dot in children(plot, Makie.Scatter) if length(dot[1][]) == 4)
    @test marked.color[] == blue && line.color[] == blue
    off = only(dot for dot in children(plot, Makie.Scatter) if length(dot[1][]) == 2)
    @test first(marked.markersize[]) > first(off.markersize[])
end

@testset "paretoplot: hovering a run names it, with its gain and cost" begin
    (; plot) = draw()
    dots = children(plot, Makie.Scatter)
    hover(dot, k) = dot.inspector_label[](dot, k, dot[1][][k])
    marked = only(dot for dot in dots if length(dot[1][]) == 4)
    off = only(dot for dot in dots if length(dot[1][]) == 2)
    @test hover(marked, 1) == "A1\ngain 1\ncost 78.00 °C"
    @test hover(off, 1) == "A2\ngain 1.1\ncost 83.00 °C"
    @testset "a gain at its quantity's long digits" begin
        (; plot) = paretoplot(
            [85.04, 90.0],
            [1.0, 2.0];
            names=["A", "B"],
            gain_quantity=CalvanaPlots.TEMPERATURE,
        )
        dots = children(plot, Makie.Scatter)
        labels = [hover(dot, k) for dot in dots for k in eachindex(dot[1][])]
        @test "A\ngain 85.04 °C\ncost 1" in labels
    end
end

@testset "paretoplot: a run past the limit is faded and off the front" begin
    (; plot) = draw(; limit=95)
    @test plot.front_runs[] == [1, 5, 3]
    dots = children(plot, Makie.Scatter)
    past = only(dot for dot in dots if dot[1][] == [Makie.Point2f(1.30, 99.0)])
    @test past.color[].alpha ≈ CalvanaPlots._STYLE.compared_alpha
    @test "limit 95 °C" in texts(plot)
    limit = only(children(plot, Makie.HLines))
    @test limit[1][] == [95.0]
    @test limit.linestyle[] == CalvanaPlots._STYLE.limit_linestyle
    label = only(
        child for child in children(plot, Makie.Text) if child.text[] == ["limit 95 °C"]
    )
    @test label[1][] == [Makie.Point2f(1.30, 95)]
    @test label.align[] == (:right, :bottom)
end

@testset "paretoplot: no limit written where no run has a gain to write it at" begin
    (; plot) = paretoplot([NaN, NaN], [1.0, 2.0]; limit=3)
    @test isempty(children(plot, Makie.Text))
end

@testset "paretoplot: the runs off the front take the style's grey, not the front's" begin
    (; plot) = draw()
    dots = children(plot, Makie.Scatter)
    off = only(dot for dot in dots if length(dot[1][]) == 2)  # A2 and B1
    grey = Makie.to_color(CalvanaPlots._STYLE.hint_color)
    @test (off.color[].r, off.color[].g, off.color[].b) == (grey.r, grey.g, grey.b)
    @test off.color[].alpha == 1
end

@testset "paretoplot: the staircase, up at the slower run, then across" begin
    (; plot) = draw(; front=:steps)
    line = only(children(plot, Makie.Lines))
    @test line[1][][1:3] ==
        [Makie.Point2f(1.00, 78.0), Makie.Point2f(1.00, 80.0), Makie.Point2f(1.15, 80.0)]
end

@testset "paretoplot: which way is better follows the cost's quantity" begin
    # A margin is better higher: the fastest run, also the one with the most room, beats
    # every other.
    (; plot) = paretoplot(PARETO_SPEEDS, PARETO_PEAKS; cost_quantity=CalvanaPlots.MARGIN)
    @test plot.front_runs[] == [6]
    # A temperature as the gain is better lower: the coolest run, also the slowest, wins.
    (; plot) = paretoplot(
        PARETO_SPEEDS, PARETO_PEAKS; gain_quantity=CalvanaPlots.TEMPERATURE
    )
    @test plot.front_runs[] == [1]
end

@testset "paretoplot: the axes are labelled as given, or by their quantity" begin
    (; axis) = draw(; gain_label="Speed (relative)")
    @test axis.xlabel[] == "Speed (relative)"
    @test axis.ylabel[] == "Temperature (°C)"
    gain = paretoplot(PARETO_SPEEDS, PARETO_PEAKS; gain_quantity=CalvanaPlots.TEMPERATURE)
    @test gain.axis.xlabel[] == "Temperature (°C)"
    @testset "in the engine's units, by the quantity in the engine's unit" begin
        engine = paretoplot(
            [300.0, 310.0],
            [1.0, 2.0];
            gain_quantity=CalvanaPlots.TEMPERATURE,
            units=:engine,
        )
        @test engine.axis.xlabel[] == "Temperature (K)"
    end
end

@testset "paretoplot passes a label that is not a string on to the axis" begin
    # isempty was asked of every label, and a Symbol or rich text threw a MethodError.
    (; axis) = paretoplot(PARETO_SPEEDS, PARETO_PEAKS; gain_label=Makie.rich("Speed"))
    @test axis.xlabel[] isa Makie.RichText
end

@testset "paretoplot: a run with a value that is not finite is not drawn" begin
    (; plot) = paretoplot([1.0, NaN, 2.0], [80.0, 70.0, 90.0])
    @test plot.front_runs[] == [1, 3]
    @test all(
        dot -> all(point -> all(isfinite, point), dot[1][]), children(plot, Makie.Scatter)
    )
    (; plot) = paretoplot([1.0, 2.0], [80.0, NaN])
    @test all(
        dot -> all(point -> all(isfinite, point), dot[1][]), children(plot, Makie.Scatter)
    )
end

@testset "paretoplot refuses values that do not fit" begin
    @test_throws DimensionMismatch paretoplot(PARETO_SPEEDS, PARETO_PEAKS[1:5])
    @test_throws DimensionMismatch paretoplot(PARETO_SPEEDS, PARETO_PEAKS; names=["A1"])
    @test_throws "a single name" paretoplot(PARETO_SPEEDS, PARETO_PEAKS; names="A1")
    @test_throws "front is :curve" paretoplot(PARETO_SPEEDS, PARETO_PEAKS; front=:curve)
    # A quantity that is not one is refused by its keyword; it was named "quantity".
    cost = "ArgumentError: cost_quantity is :K; expected a Quantity"
    gain = "ArgumentError: gain_quantity is :K; expected a Quantity"
    @test_throws cost paretoplot(PARETO_SPEEDS, PARETO_PEAKS; cost_quantity=:K)
    @test_throws gain paretoplot(PARETO_SPEEDS, PARETO_PEAKS; gain_quantity=:K)
    axis = Makie.Axis(Makie.Figure()[1, 1])
    @test_throws cost paretoplot!(axis, PARETO_SPEEDS, PARETO_PEAKS; cost_quantity=:K)
    @test_throws gain paretoplot!(axis, PARETO_SPEEDS, PARETO_PEAKS; gain_quantity=:K)
    @test_throws "one name per run" paretoplot(PARETO_SPEEDS, PARETO_PEAKS; names=["A1"])
end

@testset "paretoplot draws into a position and into an axis" begin
    figure = Makie.Figure()
    (; axis, plot) = paretoplot(figure[1, 1], PARETO_SPEEDS, PARETO_PEAKS)
    @test plot isa CalvanaPlots.ParetoPlot
    @test paretoplot!(axis, PARETO_SPEEDS, PARETO_PEAKS) isa CalvanaPlots.ParetoPlot
end

@testset "paretoplot names unnamed runs by number, and draws into a 2D axis" begin
    @test "run 1" in texts(paretoplot(PARETO_SPEEDS, PARETO_PEAKS).plot)
    @test Makie.args_preferred_axis(
        CalvanaPlots.ParetoPlot, PARETO_SPEEDS, PARETO_PEAKS
    ) === Makie.Axis
end

@testset "paretoplot refuses a limit that is not a number" begin
    # A string or a tuple failed with a MethodError naming nothing.
    @test_throws "expected one number on the cost" paretoplot(
        PARETO_SPEEDS, PARETO_PEAKS; limit="95"
    )
    @test_throws ArgumentError paretoplot(PARETO_SPEEDS, PARETO_PEAKS; limit=(95, 90))
end

@testset "paretoplot widens its axis so that every name of the front fits" begin
    long = "a run named long enough to reach far"
    (; axis, plot) = paretoplot([1.0, 2.0], [80.0, 90.0]; names=["short", long])
    width = axis.scene.viewport[].widths[1]
    (xlow, xhigh) = axis.limits[][1]
    fontsize = plot.name_fontsize[]
    written = CalvanaPlots._fitted_name(long, fontsize)
    reach = CalvanaPlots._STYLE.glyph_width * fontsize * length(written) + 5
    # The name at x = 2 ends `reach` pixels to its right, inside the span.
    @test 2.0 + reach * (xhigh - xlow) / width <= xhigh + 1e-9
    (ylow, _) = axis.limits[][2]
    @test ylow < 80.0
end

@testset "paretoplot cuts a long name to the style's width; hovering gives it whole" begin
    long = "a run named at much greater length than fits"
    (; plot) = paretoplot([1.0, 2.0], [80.0, 90.0]; names=["short", long])
    written = only(
        child for child in children(plot, Makie.Text) if "short" in string.(child.text[])
    )
    cut = last(written.text[])
    @test endswith(cut, "…") && startswith(long, chop(cut))
    marked = only(dot for dot in children(plot, Makie.Scatter) if length(dot[1][]) == 2)
    @test startswith(marked.inspector_label[](marked, 2, marked[1][][2]), long)
end
