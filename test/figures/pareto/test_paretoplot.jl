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
end

@testset "paretoplot: a run past the limit is faded and off the front" begin
    (; plot) = draw(; limit=95)
    @test plot.front_runs[] == [1, 5, 3]
    dots = children(plot, Makie.Scatter)
    past = only(dot for dot in dots if dot[1][] == [Makie.Point2f(1.30, 99.0)])
    @test past.color[].alpha ≈ CalvanaPlots._STYLE.compared_alpha
    @test "limit 95 °C" in texts(plot)
end

@testset "paretoplot: the runs off the front take the style's grey, not the front's" begin
    (; plot) = draw()
    dots = children(plot, Makie.Scatter)
    off = only(dot for dot in dots if length(dot[1][]) == 2)  # A2 and B1
    grey = Makie.to_color(CalvanaPlots._STYLE.hint_color)
    @test (off.color[].r, off.color[].g, off.color[].b) == (grey.r, grey.g, grey.b)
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
end

@testset "paretoplot: the axes are labelled as given, or by their quantity" begin
    (; axis) = draw(; gain_label="Speed (relative)")
    @test axis.xlabel[] == "Speed (relative)"
    @test axis.ylabel[] == "Temperature (°C)"
end

@testset "paretoplot: a run with a value that is not finite is not drawn" begin
    (; plot) = paretoplot([1.0, NaN, 2.0], [80.0, 70.0, 90.0])
    @test plot.front_runs[] == [1, 3]
    @test all(
        dot -> all(point -> all(isfinite, point), dot[1][]), children(plot, Makie.Scatter)
    )
end

@testset "paretoplot refuses values that do not fit" begin
    @test_throws DimensionMismatch paretoplot(PARETO_SPEEDS, PARETO_PEAKS[1:5])
    @test_throws DimensionMismatch paretoplot(PARETO_SPEEDS, PARETO_PEAKS; names=["A1"])
    @test_throws "a single name" paretoplot(PARETO_SPEEDS, PARETO_PEAKS; names="A1")
    @test_throws "front is :curve" paretoplot(PARETO_SPEEDS, PARETO_PEAKS; front=:curve)
    @test_throws ArgumentError paretoplot(PARETO_SPEEDS, PARETO_PEAKS; cost_quantity=:K)
end

@testset "paretoplot draws into a position and into an axis" begin
    figure = Makie.Figure()
    (; axis, plot) = paretoplot(figure[1, 1], PARETO_SPEEDS, PARETO_PEAKS)
    @test plot isa CalvanaPlots.ParetoPlot
    @test paretoplot!(axis, PARETO_SPEEDS, PARETO_PEAKS) isa CalvanaPlots.ParetoPlot
end
