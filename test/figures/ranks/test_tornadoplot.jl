# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

const SETTINGS = ["sink transfer", "paste thickness", "ambient"]
const LOW = [95.0, 84.0, 85.0]
const HIGH = [79.0, 89.0, 87.0]

scatters(plot) = filter(child -> child isa Makie.Scatter, plot.plots)

@testset "one row per setting, the widest gap on top" begin
    figure, axis, plot = tornadoplot(
        reverse(SETTINGS), reverse(LOW), reverse(HIGH); quantity=CalvanaPlots.TEMPERATURE
    )
    @test plot.names[] == SETTINGS
    @test plot.positions[] == [3.0, 2.0, 1.0]
    @test axis.yticks[] == ([3.0, 2.0, 1.0], SETTINGS)
    @test axis.xlabel[] == "Temperature (°C)"
    @testset "each row's answer low and high, as given, in the unit shown" begin
        @test plot.dots[] == [:low, :high]
        @test plot.values[] == [LOW HIGH]
    end
    @testset "low and high told apart by colour, the line grey" begin
        low, high = scatters(plot)
        @test Makie.to_value(low.color) == Makie.to_color("#0072B2")
        @test Makie.to_value(high.color) == Makie.to_color("#D55E00")
        join = first(filter(child -> child isa Makie.LineSegments, plot.plots))
        @test Makie.to_color(Makie.to_value(join.color)) ==
            Makie.to_color(CalvanaPlots._STYLE.tornadoplot.color)
    end
end

@testset "the baseline, one dotted line across the rows, named in the legend" begin
    figure, axis, plot = tornadoplot(SETTINGS, LOW, HIGH; baseline=86.0)
    line = only(filter(child -> child isa Makie.VLines, plot.plots))
    @test Makie.to_value(line.arg1) == [86.0]
    legend = only(filter(block -> block isa Makie.Legend, figure.content))
    @test [entry.label[] for entry in legend.entrygroups[][1][2]] == ["low", "high", "baseline"]
    @testset "no line and no entry where none is given" begin
        bare_figure, _, bare = tornadoplot(SETTINGS, LOW, HIGH)
        @test !any(child -> child isa Makie.VLines, bare.plots)
        bare_legend = only(filter(block -> block isa Makie.Legend, bare_figure.content))
        @test [entry.label[] for entry in bare_legend.entrygroups[][1][2]] == ["low", "high"]
    end
end

@testset "a setting with an answer missing goes last" begin
    plot = tornadoplot(SETTINGS, [NaN, 84.0, 85.0], HIGH).plot
    @test plot.names[] == ["paste thickness", "ambient", "sink transfer"]
end

@testset "answers of the wrong length are refused" begin
    @test_throws DimensionMismatch tornadoplot(SETTINGS, LOW, HIGH[1:2])
    @test_throws DimensionMismatch tornadoplot(SETTINGS[1:2], LOW, HIGH)
    @test_throws ArgumentError tornadoplot(SETTINGS, LOW, HIGH; quantity=:temperature)
end

@testset "a second tornado on the first's rows, as a run compared against" begin
    figure, axis, plot = tornadoplot(SETTINGS, LOW, HIGH; baseline=86.0)
    # Its own order would put the ambient first; it takes the first tornado's rows instead,
    # with no warning.
    compared = @test_logs tornadoplot!(
        axis, SETTINGS, [80.0, 85.0, 80.0], [80.0, 86.0, 90.0]; baseline=84.0
    )
    @test compared.compared[]
    dodge = CalvanaPlots._STYLE.rankplot.compared_dodge
    @test compared.positions[] ≈ [1.0, 2.0, 3.0] .- dodge
    @test compared.names[] == ["ambient", "paste thickness", "sink transfer"]
    @test !any(child -> child isa Makie.VLines, compared.plots)
end

@testset "drawn into a cell of a figure, with its legend beside it" begin
    figure = Makie.Figure()
    axis, plot = tornadoplot(figure[1, 2], SETTINGS, LOW, HIGH; baseline=86.0)
    @test plot.names[] == SETTINGS
    @test CalvanaPlots._legend_of(axis) !== nothing
end

@testset "what the tornado sets itself is refused, with the reason" begin
    @test_throws "by the gap" tornadoplot(SETTINGS, LOW, HIGH; sort=:high)
    @test_throws ":low and :high" tornadoplot(SETTINGS, LOW, HIGH; dots=[:x, :y])
    @test_throws "as baseline" tornadoplot(SETTINGS, LOW, HIGH; reference=86.0)
    @test_throws "reference_label" tornadoplot(SETTINGS, LOW, HIGH; reference_label="x")
end

@testset "a baseline that is not finite: no line and no legend entry" begin
    for baseline in (NaN, Inf)
        figure, axis, plot = tornadoplot(SETTINGS, LOW, HIGH; baseline)
        @test !any(child -> child isa Makie.VLines, plot.plots)
        legend = only(filter(block -> block isa Makie.Legend, figure.content))
        @test [entry.label[] for entry in legend.entrygroups[][1][2]] == ["low", "high"]
    end
end

@testset "the legend follows legend=, as rankplot's does" begin
    hidden = tornadoplot(["fan", "pump"], [1.0, 2.0], [3.0, 5.0]; legend=false).axis
    @test CalvanaPlots._legend_of(hidden) === nothing
    shown = tornadoplot(["fan", "pump"], [1.0, 2.0], [3.0, 5.0]; legend=true).axis
    @test CalvanaPlots._legend_of(shown) !== nothing
end
