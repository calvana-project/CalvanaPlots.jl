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
        @test Makie.to_value(average.color) == Makie.RGBAf(1, 1, 1, 1)
        @test Makie.to_value(peak.color) == first(CalvanaPlots._group_colors())
    end
    @testset "each limit a dotted mark, topped by its dot's marker" begin
        marks = filter(child -> child isa Makie.LineSegments, plot.plots)[2:end]
        @test all(mark -> Makie.to_value(mark.linestyle) == drawn_linestyle(:dot), marks)
        @test length(scatters(plot)) == 4  # two dots, two limits' markers
    end
    @testset "a legend of the dots and the limits" begin
        legend = only(filter(block -> block isa Makie.Legend, figure.content))
        @test [entry.label[] for entry in legend.entrygroups[][1][2]] == ["average", "peak", "average limit", "peak limit"]
    end
end

@testset "with no limits, the worst first, or the order given" begin
    hotter = CalvanaPlots.Quantity(:t, "T", "°C", 1, 0; worse=:higher)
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
    join = first(filter(child -> child isa Makie.LineSegments, compared.plots))
    @test Makie.to_value(join.linestyle) ==
        drawn_linestyle(CalvanaPlots._STYLE.compared_linestyle)
    @test Makie.to_value(scatters(compared)[2].color).alpha ≈
        CalvanaPlots._STYLE.compared_alpha
    @testset "the legend names the run compared against" begin
        legend = last(CalvanaPlots._RANK_LEGENDS[axis])
        @test last([entry.label[] for entry in legend.entrygroups[][1][2]]) == "previous run"
        rankplot!(
            axis, ["GPU"], [69.0 87.0]; dots=[:average, :peak], label="before the fix"
        )
        legend = last(CalvanaPlots._RANK_LEGENDS[axis])
        @test last([entry.label[] for entry in legend.entrygroups[][1][2]]) == "before the fix"
    end
    @testset "a row the first does not have is left out, with a warning" begin
        @test_logs (:warn, r"NPU") rankplot!(
            axis, ["NPU"], [60.0 70.0]; dots=[:average, :peak]
        )
    end
end

@testset "from a run, its groups' dots, in the unit shown" begin
    (; run) = two_node_run()
    figure, axis, plot = rankplot(run; limits=Dict("/SOC/*" => (peak=46.0,)))
    @test sort(plot.names[]) == ["CACHE", "CORE"]
    @test axis.xlabel[] == "Temperature (°C)"
    @test all(value -> 40 < value < 50, plot.values[])  # °C, not K
    @test plot.dots[] == [:average, :peak]
    @test_throws "not :median" rankplot(run; dots=[:median])
end
