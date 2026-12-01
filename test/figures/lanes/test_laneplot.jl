# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

include(joinpath(@__DIR__, "..", "..", "run_fixture.jl"))

const LANES = ["core0", "core0", "core1"]
const STARTS = [0.0, 2e-3, 0.5e-3]
const STOPS = [2e-3, 5e-3, 4e-3]
const WORK = ["fft", "gemm", "fft"]

polys(plot) = filter(child -> child isa Makie.Poly, plot.plots)
function legend_labels(axis)
    return [entry.label[] for entry in CalvanaPlots._legend_of(axis).entrygroups[][1][2]]
end

@testset "a lane per name, a bar per interval, coloured by what it is" begin
    figure, axis, plot = laneplot(LANES, STARTS, STOPS, WORK)
    @test plot.lanes[] == ["core0", "core1"]
    @test axis.yticks[] == ([2, 1], ["core0", "core1"])
    @test axis.xlabel[] == "Time (ms)"
    @test plot.starts[] ≈ [0.0, 2.0, 0.5]  # in ms
    @testset "one call per category, in the group colours in turn" begin
        fft, gemm = polys(plot)
        palette = CalvanaPlots._group_colors()
        @test Makie.to_value(fft.color) == palette[1]
        @test Makie.to_value(gemm.color) == palette[2]
        @test length(Makie.to_value(fft.arg1)) == 2  # both fft bars, on two lanes
    end
    @test legend_labels(axis) == ["fft", "gemm"]
    @testset "colours given for some categories" begin
        plot = laneplot(LANES, STARTS, STOPS, WORK; colors=Dict("gemm" => :red)).plot
        @test Makie.to_value(polys(plot)[2].color) == Makie.to_color(:red)
        @test Makie.to_value(polys(plot)[1].color) == first(CalvanaPlots._group_colors())
    end
    @test_throws DimensionMismatch laneplot(LANES, STARTS, STOPS, WORK[1:2])
end

@testset "a state at every Step, cut where it changes, a value behind" begin
    edges = collect(0.0:1e-3:4e-3)
    states = [:a :a :b :b; :c :c :c :c]
    figure, axis, plot = laneplot(edges, states)
    @test plot.lanes[] == ["Lane 1", "Lane 2"]
    @test length(plot.starts[]) == 3
    @test_throws DimensionMismatch laneplot(edges, states; lanes=["only one"])
    @testset "the value behind as each lane's ground, the bars outlined over it" begin
        background = (edges, [40.0 50.0 60.0 70.0; 45.0 45.0 45.0 45.0])
        plot = laneplot(edges, states; background, quantity=CalvanaPlots.TEMPERATURE).plot
        ground = only(filter(child -> child isa Makie.Heatmap, plot.plots))
        @test size(Makie.to_value(ground[3])) == (4, 2)
        @test plot.outlined[]
        @test all(bar -> Makie.to_value(bar.strokewidth) > 0, polys(plot))
        @test_throws DimensionMismatch laneplot(
            edges, states; background=(edges, [1.0 2.0 3.0 4.0])
        )
    end
    @testset "merge=false draws every interval" begin
        flicker = reshape([isodd(step) ? :a : :b for step in 1:5000], 1, :)
        flicker_edges = collect(range(0.0, 1.0; length=5001))
        @test length(laneplot(flicker_edges, flicker).plot.starts[]) < 5000
        @test length(laneplot(flicker_edges, flicker; merge=false).plot.starts[]) == 5000
    end
end

@testset "a run's leader, each group in its own colour" begin
    (; run) = two_node_run()
    figure, axis, plot = laneplot(run, :leader)
    @test plot.lanes[] == ["leader"]
    @test issubset(legend_labels(axis), ["CORE", "CACHE"])
    palette = CalvanaPlots._group_colors()
    @test all(pair -> last(pair) == palette[first(pair)], plot.category_colors[])
    @test_throws "not :hottest" laneplot(run, :hottest)
end

@testset "a run against its limits: a lane per group with one, its totals at the end" begin
    (; run) = two_node_run()
    lines = CalvanaPlots._run_lane_lines(run, nothing, CalvanaPlots.TEMPERATURE, nothing)
    limit = (minimum(lines.values[1, :]) + maximum(lines.values[1, :])) / 2
    figure, axis, plot = laneplot(run; limits=Dict("/SOC/CORE" => (peak=limit,)), band=0.01)
    @test plot.lanes[] == ["CORE"]
    totals = CalvanaPlots._limit_totals(
        lines.edges, lines.values[1, :], limit, 0.01, :higher
    )
    @test only(plot.totals[]) == CalvanaPlots._totals_text(
        totals, 0.01, CalvanaPlots.TEMPERATURE, CalvanaPlots._time_unit(last(lines.edges))
    )
    @test startswith(only(plot.totals[]), "$(totals.count)×")
    @testset "bars in the limit's colour, outlined over the line, no legend" begin
        @test all(
            bar ->
                Makie.to_value(bar.strokecolor) ==
                Makie.to_color(CalvanaPlots._STYLE.limit_color),
            polys(plot),
        )
        @test any(child -> child isa Makie.Heatmap, plot.plots)
        @test CalvanaPlots._legend_of(axis) === nothing
    end
    @testset "a lane never over says so" begin
        never = laneplot(run; limits=Dict("CORE" => (peak=1000,))).plot
        @test only(never.totals[]) == "never over"
    end
    @testset "no background where none is asked for" begin
        bare = laneplot(run; limits=Dict("CORE" => (peak=limit,)), background=false).plot
        @test !any(child -> child isa Makie.Heatmap, bare.plots)
    end
    @test_throws "need limits" laneplot(run)
end

@testset "drawn into a cell of a figure, with its legend beside it" begin
    figure = Makie.Figure()
    axis, plot = laneplot(figure[1, 2], LANES, STARTS, STOPS, WORK)
    @test plot.lanes[] == ["core0", "core1"]
    @test CalvanaPlots._legend_of(axis) !== nothing
end
