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
    @test axis.yticks[] == ([-1, -2], ["core0", "core1"])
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
    @testset "no text over the lanes" begin
        @test !any(child -> child isa Union{Makie.Text,Makie.TextLabel}, plot.plots)
    end
    @testset "colours given for some categories" begin
        plot =
            laneplot(LANES, STARTS, STOPS, WORK; category_colors=Dict("gemm" => :red)).plot
        @test Makie.to_value(polys(plot)[2].color) == Makie.to_color(:red)
        @test Makie.to_value(polys(plot)[1].color) == first(CalvanaPlots._group_colors())
    end
    @test_throws DimensionMismatch laneplot(LANES, STARTS, STOPS, WORK[1:2])
end

@testset "a category of nothing or missing draws nothing, as in the sampled form" begin
    figure, axis, plot = laneplot(LANES, STARTS, STOPS, ["fft", missing, nothing])
    @test plot.categories[] == ["fft"]
    @test legend_labels(axis) == ["fft"]
end

@testset "an interval with its stop before its start, or not finite, is refused" begin
    @test_throws "interval 2, of lane \"core0\", runs from 0.002 to 0.001" laneplot(
        LANES, STARTS, [2e-3, 1e-3, 4e-3], WORK
    )
    @test_throws "both finite" laneplot(LANES, STARTS, [2e-3, Inf, 4e-3], WORK)
    @test_throws "both finite" laneplot(LANES, [NaN, 2e-3, 0.5e-3], STOPS, WORK)
end

@testset "a second call into the axis adds its lanes below, the ticks naming all" begin
    figure = Makie.Figure()
    axis = Makie.Axis(figure[1, 1])
    laneplot!(axis, LANES, STARTS, STOPS, WORK)
    second = laneplot!(axis, ["dsp"], [1e-3], [3e-3], ["fir"])
    @test axis.yticks[] == ([-1, -2, -3], ["core0", "core1", "dsp"])
    @test CalvanaPlots._lane_height(second, 1) == -3
    @testset "in the first call's time unit" begin
        @test second.time_unit[] == "ms"
        @test second.starts[] ≈ [1.0]
    end
    @test CalvanaPlots._legend_of(axis) === nothing  # laneplot! makes no legend
end

@testset "a state at every Step, cut where it changes, a value behind" begin
    edges = collect(0.0:1e-3:4e-3)
    states = [:a :a :b :b; :c :c :c :c]
    figure, axis, plot = laneplot(edges, states)
    @test plot.lanes[] == ["Lane 1", "Lane 2"]
    @test length(plot.starts[]) == 3
    @test_throws DimensionMismatch laneplot(edges, states; lanes=["only one"])
    @testset "the value behind as each lane's ground, the bars outlined over it" begin
        values = [40.0 50.0 60.0 70.0; 45.0 45.0 45.0 45.0]
        plot = laneplot(
            edges, states; background=(edges, values), quantity=CalvanaPlots.TEMPERATURE
        ).plot
        ground = only(filter(child -> child isa Makie.Heatmap, plot.plots))
        @test size(Makie.to_value(ground[3])) == (4, 2)
        @test plot.outlined[]
        @test all(bar -> Makie.to_value(bar.strokewidth) > 0, polys(plot))
        @testset "over the quantity's fixed range, or the values' own" begin
            @test plot.colorrange[] == (0.0, 120.0)  # °C, the style's fixed range
            own = laneplot(
                edges,
                states;
                background=(edges, values),
                quantity=CalvanaPlots.TEMPERATURE,
                background_range=:values,
            ).plot
            @test own.colorrange[] == (40.0, 70.0)
            @test_throws ":fixed or :values" laneplot(
                edges, states; background=(edges, values), background_range=:run
            )
        end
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
    @test all(pair -> last(pair) == palette[first(pair)], plot.legend_colors[])
    @test_throws "not :hottest" laneplot(run, :hottest)
end

@testset "a run against its limits: a lane per group with one, a bar per excursion" begin
    (; run) = two_node_run()
    lines = CalvanaPlots._run_lane_lines(run, nothing, CalvanaPlots.TEMPERATURE, nothing)
    limit = (minimum(lines.values[1, :]) + maximum(lines.values[1, :])) / 2
    figure, axis, plot = laneplot(
        run; limits=Dict("/SOC/CORE" => (peak=limit,)), gate=0.01, band=0.01
    )
    @test plot.lanes[] == ["CORE"]
    expected = CalvanaPlots._limit_lanes(
        lines.edges, lines.values[1:1, :], [limit], [0.01], [0.01], :higher
    )
    @testset "the totals, a row per lane, kept on the plot" begin
        row = only(plot.totals[])
        @test row.lane == "CORE"
        @test row.count == only(expected.totals.count) >= 1
        @test row.time_over == only(expected.totals.time_over)
        @test isequal(row.rise, only(expected.totals.rise))
    end
    @testset "bars in the limit's colour, outlined over the line, no legend" begin
        limit_color = Makie.to_color(CalvanaPlots._STYLE.limit_color)
        @test all(bar -> Makie.to_value(bar.strokecolor) == limit_color, polys(plot))
        @test any(child -> child isa Makie.Heatmap, plot.plots)
        @test CalvanaPlots._legend_of(axis) === nothing
    end
    @testset "a lane never over counts none" begin
        never = laneplot(run; limits=Dict("CORE" => (peak=1000,))).plot
        @test only(never.totals[]).count == 0
    end
    @testset "no background where none is asked for, the axis still the run's" begin
        bare = laneplot(run; limits=Dict("CORE" => (peak=1000,)), background=false)
        @test !any(child -> child isa Makie.Heatmap, bare.plot.plots)
        @test bare.axis.xlabel[] == "Time (ms)"  # the run's 3 ms, not a default second
    end
    @testset "the conventions reach the count" begin
        exact = laneplot(
            run;
            limits=Dict("CORE" => (peak=limit,)),
            gate=0.01,
            band=0.01,
            conventions=(; count_open_end=false),
        ).plot
        @test only(exact.totals[]).count <= only(expected.totals.count)
    end
    @test_throws "need limits" laneplot(run)
end

@testset "the gate and the band from the quantity, absolute or relative to the limit" begin
    @test CalvanaPlots._excursion_levels(
        CalvanaPlots.TEMPERATURE, 95.0, nothing, nothing
    ) == (3.0, 10.0)
    @test all(
        CalvanaPlots._excursion_levels(CalvanaPlots.POWER, 300.0, nothing, nothing) .≈
        (6.0, 30.0),
    )
    @test all(
        CalvanaPlots._excursion_levels(CalvanaPlots.POWER, 300.0, 1.0, nothing) .≈
        (1.0, 30.0),
    )
    @testset "a quantity with none in the style must be given them" begin
        @test_throws "no gate and band" CalvanaPlots._excursion_levels(
            CalvanaPlots.POWER_DENSITY, 1.0, nothing, nothing
        )
        @test CalvanaPlots._excursion_levels(CalvanaPlots.POWER_DENSITY, 1.0, 0.1, 0.2) ==
            (0.1, 0.2)
    end
end

@testset "drawn into a cell of a figure, with its legend beside it" begin
    figure = Makie.Figure()
    axis, plot = laneplot(figure[1, 2], LANES, STARTS, STOPS, WORK)
    @test plot.lanes[] == ["core0", "core1"]
    @test CalvanaPlots._legend_of(axis) !== nothing
end
