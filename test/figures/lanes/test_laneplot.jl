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
            @test plot.lane_colorrange[] == (0.0, 120.0)  # °C, the style's fixed range
            own = laneplot(
                edges,
                states;
                background=(edges, values),
                quantity=CalvanaPlots.TEMPERATURE,
                background_range=:values,
            ).plot
            @test own.lane_colorrange[] == (40.0, 70.0)
            @test_throws ":fixed or :values" laneplot(
                edges, states; background=(edges, values), background_range=:run
            )
        end
        @testset "a margin behind the lanes is centred on zero, as on a map" begin
            margins = [-2.0 5.0 3.0 1.0; 4.0 4.0 4.0 4.0]
            centred = laneplot(
                edges, states; background=(edges, margins), quantity=CalvanaPlots.MARGIN
            ).plot
            @test centred.lane_colorrange[] == (-5.0, 5.0)  # was (-2, 5), not centred
        end
        @testset "one value behind spans it and one more, as on a map" begin
            flat = fill(45.0, 2, 4)
            single = laneplot(edges, states; background=(edges, flat)).plot
            @test single.lane_colorrange[] == (45.0, 46.0)  # was (44.5, 45.5)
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

@testset "lines of plain numbers against their limits" begin
    edges = collect(0.0:1e-3:5e-3)
    lines = [80.0 96 91 96 80; 70 70 70 70 70]
    limits = Dict("GPU" => (peak=95,), "IO" => (peak=90,))
    figure, axis, plot = laneplot(
        edges, lines; lanes=["GPU", "IO"], limits, gate=3, band=10
    )
    @test plot.lanes[] == ["GPU", "IO"]
    @test [row.count for row in plot.totals[]] == [2, 0]
    @testset "plain numbers have no gate and band in the style" begin
        @test_throws "plain numbers no gate and band" laneplot(
            edges, lines; lanes=["GPU", "IO"], limits
        )
        temperature = laneplot(
            edges, lines; lanes=["GPU", "IO"], limits, quantity=CalvanaPlots.TEMPERATURE
        ).plot
        @test [row.count for row in temperature.totals[]] == [2, 0]
    end
    @testset "a single Step over the limit is never lost to the merge" begin
        long_edges = collect(range(0.0, 1.0; length=10_001))
        long_line = fill(80.0, 1, 10_000)
        long_line[5000] = 96.0
        once = laneplot(
            long_edges,
            long_line;
            lanes=["GPU"],
            limits=Dict("GPU" => (peak=95,)),
            gate=3,
            band=10,
        ).plot
        @test only(once.totals[]).count == 1
        @test length(once.starts[]) == 1
        # Widened to the whole pixel column it falls in, a column of the 1 s shown.
        factor = CalvanaPlots._named_time_unit(once.time_unit[]).factor
        width = (once.stops[][1] - once.starts[][1]) * factor
        @test width ≈ 1 / CalvanaPlots._STYLE.columns
    end
    @testset "the conventions reach the count, and a misspelt one is refused" begin
        at_limit = [80.0 95 80]
        strict = laneplot(
            [0.0, 1, 2, 3],
            at_limit;
            limits=Dict("Lane 1" => (peak=95,)),
            gate=3,
            band=10,
        ).plot
        @test only(strict.totals[]).count == 0
        inclusive = laneplot(
            [0.0, 1, 2, 3],
            at_limit;
            limits=Dict("Lane 1" => (peak=95,)),
            gate=3,
            band=10,
            conventions=(; strict=false),
        ).plot
        @test only(inclusive.totals[]).count == 1
        @test_throws "no convention named :strictly" laneplot(
            [0.0, 1, 2, 3],
            at_limit;
            limits=Dict("Lane 1" => (peak=95,)),
            gate=3,
            band=10,
            conventions=(; strictly=false),
        )
    end
    @testset "a quantity worse lower is bounded by a floor under its trough" begin
        margins = [8.0 4.0 6.0 3.0 8.0]  # a margin, in K, dropping below 5 twice
        below = laneplot(
            edges,
            margins;
            lanes=["GPU"],
            limits=Dict("GPU" => (trough=5,)),
            quantity=CalvanaPlots.MARGIN,
            gate=0.5,
            band=2,
        ).plot
        @test only(below.totals[]).count == 2
        # A limit on its peak is a ceiling, not the floor of a margin: no lane is drawn.
        ceiling = @test_logs (:warn, r":peak") match_mode = :any laneplot(
            edges,
            margins;
            lanes=["GPU"],
            limits=Dict("GPU" => (peak=5,)),
            quantity=CalvanaPlots.MARGIN,
            gate=0.5,
            band=2,
        )
        @test isempty(ceiling.plot.totals[])
    end
    @test_throws "lines against limits are numbers" laneplot(
        [0.0, 1, 2], [:a :b]; limits=Dict("Lane 1" => (peak=1,))
    )
end

@testset "the gate and the band, scaled, and refused where they are no distance" begin
    fahrenheit = CalvanaPlots.Quantity(
        :temperature; label="Temperature", unit="°F", worse=:higher
    )
    @test all(
        CalvanaPlots._excursion_levels(fahrenheit, 203.0, nothing, nothing) .≈ (5.4, 18.0)
    )
    for (gate, band) in ((NaN, 10.0), (Inf, 10.0), (-1.0, 10.0), (3.0, -5.0))
        @test_throws "finite and not negative" CalvanaPlots._excursion_levels(
            CalvanaPlots.TEMPERATURE, 95.0, gate, band
        )
    end
    @test_throws "give both" CalvanaPlots._excursion_levels(
        CalvanaPlots.POWER_DENSITY, 1.0, 0.1, nothing
    )
end

@testset "a table with no state left still draws its lanes, with no bar" begin
    for nothing_at_all in ([nothing], [missing])
        plot = laneplot(["a"], [0.0], [1.0], nothing_at_all).plot
        @test plot.lanes[] == ["a"]
        @test isempty(polys(plot))
    end
end

@testset "an instant draws nothing and has no legend entry" begin
    figure, axis, plot = laneplot(["a", "a"], [0.0, 1.0], [1.0, 1.0], ["x", "y"])
    @test plot.categories[] == ["x"]
    @test legend_labels(axis) == ["x"]
end

@testset "the legend names only the categories still drawn" begin
    # :b, a tenth of a column wide inside a column :a holds, is merged away.
    starts, stops = [0.0, 0.4999, 0.5], [0.4999, 0.5, 1.0]
    figure, axis, plot = laneplot(["l", "l", "l"], starts, stops, [:a, :b, :a])
    @test legend_labels(axis) == ["a"]
    @test only(polys(plot)).color[] == first(CalvanaPlots._group_colors())
end

@testset "edges of the value behind refused unless one more than its Steps" begin
    edges = collect(0.0:1e-3:4e-3)
    values = [40.0 50.0 60.0 70.0]
    @test_throws DimensionMismatch laneplot(
        edges, [:a :a :b :b]; background=(edges[1:(end - 1)], values)
    )
end

@testset "a time unit named on a second call yields to the axis's, with a warning" begin
    figure = Makie.Figure()
    axis = Makie.Axis(figure[1, 1])
    laneplot!(axis, ["a"], [0.0], [3.0], ["x"])
    second = @test_logs (:warn, r"drawing in s, not \"ms\"") laneplot!(
        axis, ["b"], [0.0], [3.0], ["y"]; time_unit="ms"
    )
    @test second.time_unit[] == "s"
    @test_logs laneplot!(axis, ["c"], [0.0], [3.0], ["z"]; time_unit="s")
end

@testset "what the figure promises of its bars, lanes, axis and ground" begin
    @test laneplot(LANES, STARTS, STOPS, WORK; axis=(xlabel="mine",)).axis.xlabel[] ==
        "mine"
    lanes = laneplot(["b", "b", "a"], [0, 1, 0.0], [1, 2, 1.0], ["x", "x", "y"]).plot
    @test lanes.lanes[] == ["b", "a"]
    @test laneplot(LANES, STARTS, STOPS, WORK; time_unit="µs").axis.xlabel[] == "Time (µs)"
    @test_throws DimensionMismatch laneplot([0.0, 1, 2], [:a :b]; lanes=["a", "b", "c"])
    @test_throws DimensionMismatch laneplot(LANES, STARTS, STOPS[1:2], WORK)
    @test_throws DimensionMismatch laneplot(LANES, STARTS, STOPS[1:2], WORK[1:2])
    @test_throws ArgumentError laneplot(["a"], [0.0], [1.0], ["x"]; quantity="K")
    @testset "a bar's place and size" begin
        function bar(start, stop)
            drawn = only(polys(laneplot(["a"], [start], [stop], ["x"]).plot))
            return Makie.to_value(drawn.arg1)[1]
        end
        @test bar(0.0, 2e-3) == Makie.Rect2f(0.0, -1.3, 2.0, 0.6)
        @test bar(1e-3, 3e-3) == Makie.Rect2f(1.0, -1.3, 2.0, 0.6)
    end
    @testset "the ground: lanes in order, edges in the axis's unit, bars hollow" begin
        edges = collect(0.0:1e-3:4e-3)
        values = [40.0 50.0 60.0 70.0; 45.0 45.0 45.0 45.0]
        plot = laneplot(
            edges,
            [:a :a :b :b; :c :c :c :c];
            background=(edges, values),
            quantity=CalvanaPlots.TEMPERATURE,
        ).plot
        ground = only(filter(child -> child isa Makie.Heatmap, plot.plots))
        @test Makie.to_value(ground[3]) == [45.0 40; 45 50; 45 60; 45 70]
        @test Makie.to_value(ground[1]) ≈ [0.0, 1, 2, 3, 4]
        @test all(bar -> Makie.to_value(bar.color) == Makie.RGBAf(0, 0, 0, 0), polys(plot))
    end
    @testset "other categories keep the group colours in turn" begin
        plot =
            laneplot(LANES, STARTS, STOPS, WORK; category_colors=Dict("fft" => :red)).plot
        @test Makie.to_value(polys(plot)[2].color) == first(CalvanaPlots._group_colors())
    end
end

@testset "a run's lanes: the ground's fixed range, the quantity checked, the unit" begin
    (; run) = two_node_run()
    lines = CalvanaPlots._run_lane_lines(run, nothing, CalvanaPlots.TEMPERATURE, nothing)
    limit = (minimum(lines.values[1, :]) + maximum(lines.values[1, :])) / 2
    plot = laneplot(run; limits=Dict("CORE" => (peak=limit,)), gate=0.01, band=0.01).plot
    @test plot.lane_colorrange[] == (0.0, 120.0)
    @test_throws ArgumentError laneplot(
        run; limits=Dict("CORE" => (peak=limit,)), quantity="K"
    )
    @testset "in the engine's units, the lines, limits and gates in K" begin
        kelvin = CalvanaPlots._run_lane_lines(
            run, nothing, CalvanaPlots._in_units(CalvanaPlots.TEMPERATURE, :engine), nothing
        )
        @test kelvin.values ≈ lines.values .+ 273.15
        engine = laneplot(
            run;
            limits=Dict("CORE" => (peak=limit + 273.15,)),
            gate=0.01,
            band=0.01,
            units=:engine,
        ).plot
        # The same excursions, the limit given in K.
        @test only(engine.totals[]).count == only(plot.totals[]).count
        @test engine.lane_colorrange[] == (273.15, 393.15)
    end
    @test laneplot(small_run().run, :leader).axis.xlabel[] == "Time (ms)"
end

@testset "the legend is capped as every figure's is, and shown below past the cap" begin
    many = CalvanaPlots._STYLE.legend_max_entries + 1
    lanes, starts, stops = fill("core0", many), collect(0.0:(many - 1)), collect(1.0:many)
    categories = ["task $k" for k in 1:many]
    @test CalvanaPlots._legend_of(laneplot(lanes, starts, stops, categories).axis) ===
        nothing
    asked = laneplot(lanes, starts, stops, categories; legend=true).axis
    @test CalvanaPlots._legend_of(asked).orientation[] == :horizontal
    few = laneplot(["core0"], [0.0], [1.0], ["fft"]; legend=false).axis
    @test CalvanaPlots._legend_of(few) === nothing
    @test_throws "legend is :yes; expected true, false or nothing" laneplot(
        ["core0"], [0.0], [1.0], ["fft"]; legend=:yes
    )
    axis = Makie.Axis(Makie.Figure()[1, 1])
    @test_throws "legend is :yes; expected true, false or nothing" laneplot!(
        axis, ["core0"], [0.0], [1.0], ["fft"]; legend=:yes
    )
end

@testset "the value behind the lanes has a colour bar, titled by its quantity" begin
    edges, values = [0.0, 1.0, 2.0], [330.0 350.0]
    figure, axis, plot = laneplot(
        ["core0"],
        [0.0],
        [2.0],
        ["fft"];
        background=(edges, values),
        quantity=CalvanaPlots.TEMPERATURE,
    )
    bar = CalvanaPlots._key_piece(axis, Makie.Colorbar)
    @test bar.label[] == "Temperature (°C)"
    @test Tuple(bar.limits[]) == plot.lane_colorrange[]
    @testset "in the engine's units, the bar in K and the style's range in K" begin
        kelvin = laneplot(
            ["core0"],
            [0.0],
            [2.0],
            ["fft"];
            background=(edges, values .+ 273.15),
            quantity=CalvanaPlots.TEMPERATURE,
            units=:engine,
        )
        bar = CalvanaPlots._key_piece(kelvin.axis, Makie.Colorbar)
        @test bar.label[] == "Temperature (K)"
        @test kelvin.plot.lane_colorrange[] == (273.15, 393.15)
    end
    @testset "a range given wins" begin
        given = laneplot(
            ["core0"], [0.0], [2.0], ["fft"]; background=(edges, values), colorrange=(1, 9)
        )
        @test given.plot.lane_colorrange[] == (1.0, 9.0)
    end
    @testset "and none where nothing is behind" begin
        plain = laneplot(["core0"], [0.0], [2.0], ["fft"])
        @test CalvanaPlots._key_piece(plain.axis, Makie.Colorbar) === nothing
        @testset "a colormap of none, where reading it threw" begin
            @test Makie.extract_colormap(plain.plot) === nothing
        end
    end
end
