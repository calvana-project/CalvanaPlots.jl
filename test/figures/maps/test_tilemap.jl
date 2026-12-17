# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using CalvanaEngine.Geometry: AARect, AARegion
include(joinpath(@__DIR__, "..", "..", "run_fixture.jl"))

const MAP_LAYERS = [
    (name=:DIE, bottom=0.0, thickness=0.1, fixed=false),
    (name=:AMBIENT, bottom=0.1, thickness=1.0, fixed=true),
]
# Three die Tiles, two under /SoC/GPU (x 0 to 2) and one under /SoC/CPU (x 2 to 4), and the
# air above them, Tile 4.
const MAP_STACK = stack_geometry(
    [
        AARegion(AARect(0, 0, 1, 1)),
        AARegion(AARect(1, 0, 2, 1)),
        AARegion(AARect(2, 0, 4, 1)),
        AARegion(AARect(0, 0, 4, 1)),
    ],
    [1, 1, 1, 2],
    MAP_LAYERS;
    leaves=["/SoC/GPU/SM0", "/SoC/GPU/SM1", "/SoC/CPU", nothing],
)
const TEMPERATURES = [45.0, 65.0, 85.0]  # one per state, in °C, the plot's unit

colorbar(figure) = only(filter(block -> block isa Makie.Colorbar, figure.content))
legend(figure) = only(filter(block -> block isa Makie.Legend, figure.content))
has_key(figure) = any(b -> b isa Union{Makie.Colorbar,Makie.Legend}, figure.content)
mesh(plot) = only(filter(child -> child isa Makie.Mesh, plot.plots))
segments(plot) = filter(child -> child isa Makie.LineSegments, plot.plots)

@testset "a map of values spans the quantity's range, with a colour bar" begin
    figure, axis, plot = tilemap(
        MAP_STACK, :DIE; color=TEMPERATURES, quantity=CalvanaPlots.TEMPERATURE
    )
    @test plot.tile_colorrange[] == (0.0, 120.0)
    @test Tuple(colorbar(figure).limits[]) == (0.0, 120.0)
    @test plot.tile_colormap[] === :turbo
    @test Makie.to_value(plot.tile_values)[1:3] ≈ [45.0, 65.0, 85.0]
    @test colorbar(figure).label[] == "Temperature (°C)"
    @test axis.aspect[] isa Makie.DataAspect
    @testset "relative spans the Layer's own Tiles" begin
        relative = tilemap(
            MAP_STACK,
            :DIE;
            color=TEMPERATURES,
            quantity=CalvanaPlots.TEMPERATURE,
            relative=true,
        ).plot
        @test relative.tile_colorrange[] == (45.0, 85.0)
        air = tilemap(MAP_STACK, :AMBIENT; color=[1.0, 2.0, 3.0, 10.0], relative=true).plot
        @test air.tile_colorrange[] == (10.0, 11.0)
    end
    @testset "the values are in the plot's units, taken as given" begin
        # The values were taken in K and converted; a map now works in one system.
        @test Makie.to_value(plot.tile_values)[1:3] == TEMPERATURES
    end
    @testset "in the engine's units, the values, the range and the bar are in K" begin
        figure, _, kelvin = tilemap(
            MAP_STACK,
            :DIE;
            color=TEMPERATURES .+ 273.15,
            quantity=CalvanaPlots.TEMPERATURE,
            units=:engine,
        )
        @test Makie.to_value(kelvin.tile_values)[1:3] == [318.15, 338.15, 358.15]
        @test kelvin.tile_colorrange[] == (273.15, 393.15)
        @test colorbar(figure).label[] == "Temperature (K)"
        @test startswith(
            last(split(mesh(kelvin).inspector_label[](mesh(kelvin), 1, nothing), '\n')),
            "Temperature 318.15 K",
        )
        @test_throws "units is :si; expected :plot or :engine" tilemap(
            MAP_STACK, :DIE; color=TEMPERATURES, units=:si
        )
    end
    @testset "one value per state leaves the air with none" begin
        plot = tilemap(MAP_STACK, :AMBIENT; color=[1.0, 2.0, 3.0]).plot
        @test isnan(Makie.to_value(plot.tile_values)[4])
    end
    @testset "values, a quantity or groups of the wrong form are refused when given" begin
        @test_throws DimensionMismatch tilemap(MAP_STACK, :DIE; color=[1.0, 2.0])
        @test_throws ArgumentError tilemap(
            MAP_STACK, :DIE; color=TEMPERATURES, quantity=:temperature
        )
        @test_throws DimensionMismatch tilemap(MAP_STACK, :DIE; groups=[1, 1])
        @test_throws "Tile 9 is not on this chip" tilemap(
            MAP_STACK, :DIE; groups=[[1, 9]], group_names=["far"]
        )
    end
end

@testset "a map in one colour has no key" begin
    figure, axis, plot = tilemap(MAP_STACK, :DIE; color=:green)
    @test all(==(Makie.to_color(:green)), Makie.to_value(plot.vertex_colors))
    @test !has_key(figure)
    plain = tilemap(MAP_STACK, :DIE).plot
    @test all(
        ==(Makie.to_color(CalvanaPlots._STYLE.tile_color)),
        Makie.to_value(plain.vertex_colors),
    )
end

@testset "a map of categories takes the group colours sorted by name, with a legend" begin
    colors = CalvanaPlots._group_colors()
    figure, axis, plot = tilemap(
        MAP_STACK, :DIE; color=[:VDD_GPU, nothing, :VDD_CPU, nothing]
    )
    categorical = plot
    vertex = Makie.to_value(plot.vertex_colors)
    @test vertex[1] == colors[2] && vertex[9] == colors[1]  # VDD_CPU sorts first
    @testset "a Tile in no category is the no-value grey, and has no entry" begin
        @test vertex[5] == Makie.to_color(CalvanaPlots._STYLE.no_value)
        entries = legend(figure).entrygroups[][1][2]
        @test [entry.label[] for entry in entries] == ["VDD_CPU", "VDD_GPU"]
        drawn = [Makie.to_color(Makie.to_value(e.elements[1].polycolor)) for e in entries]
        @test drawn == colors[1:2]
    end
    @testset "an order given wins" begin
        plot =
            tilemap(MAP_STACK, :DIE; color=[:A, :A, :B, nothing], categories=[:B, :A]).plot
        @test Makie.to_value(plot.vertex_colors)[1] == colors[2]
    end
    @testset "true and false are categories" begin
        figure, axis, plot = tilemap(MAP_STACK, :DIE; color=[true, true, false, false])
        entries = legend(figure).entrygroups[][1][2]
        @test [entry.label[] for entry in entries] == ["false", "true"]
    end
    @testset "a legend shown, unless set false" begin
        four = Symbol.("c", 1:4)
        @test !has_key(tilemap(MAP_STACK, :DIE; color=four, legend=false).figure)
        @test has_key(tilemap(MAP_STACK, :DIE; color=four).figure)
    end
    @testset "past the style's limit, left out, or below the map when asked for" begin
        limit = CalvanaPlots._STYLE.legend_max_entries
        stack(n) = stack_geometry(
            [AARegion(AARect(k - 1, 0, k, 1)) for k in 1:n],
            fill(1, n),
            [(name=:DIE, bottom=0.0, thickness=0.1, fixed=false)],
        )
        past = Symbol.("c", 1:(limit + 1))
        @test !has_key(tilemap(stack(limit + 1), :DIE; color=past).figure)
        asked = tilemap(stack(limit + 1), :DIE; color=past, legend=true).figure
        @test legend(asked).orientation[] == :horizontal
        at_limit = tilemap(stack(limit), :DIE; color=Symbol.("c", 1:limit)).figure
        @test legend(at_limit).orientation[] == :vertical
    end
    @testset "hover names the category" begin
        label = mesh(categorical).inspector_label[](mesh(categorical), 1, nothing)
        @test endswith(label, "category VDD_GPU")
    end
    @testset "categories not one per Tile are refused" begin
        @test_throws DimensionMismatch tilemap(MAP_STACK, :DIE; color=[:A, :B])
        @test_throws DimensionMismatch tilemap(MAP_STACK, :DIE; color=[:A, :B, :C, :D, :E])
    end
end

@testset "every Leaf outlined thinly, the Nodes that part the Layer thickly and named" begin
    plot = tilemap(MAP_STACK, :DIE).plot
    leaves, nodes = segments(plot)
    @test leaves.linewidth[] == CalvanaPlots._STYLE.tilemap.leaf_edge_width
    @test nodes.linewidth[] == CalvanaPlots._STYLE.tilemap.node_edge_width
    @test length(Makie.to_value(leaves.arg1)) == 24  # three Leaves, four sides each
    @test length(plot.group_lines[]) == 20  # the GPU as one shape, six pieces; the CPU four
    @test plot.name_texts[] == ["GPU", "CPU"]
    @test plot.name_positions[] == [Makie.Point2f(1, 0.5), Makie.Point2f(3, 0.5)]
    @testset "groups given replace them" begin
        plot = tilemap(MAP_STACK, :DIE; groups=[1, 1, 1, 0], group_names=["chip"]).plot
        @test plot.name_texts[] == ["chip"]
    end
    @testset "a Tile in two groups is inside both outlines" begin
        groups, group_names = [[1, 2, 3], [1]], ["all", "SM0"]
        plot = tilemap(MAP_STACK, :DIE; groups, group_names).plot
        @test plot.name_texts[] == ["all", "SM0"]
        @test length(plot.group_lines[]) == 24  # the row's eight pieces, and SM0's four
    end
    @testset "a mark given wins over the style's" begin
        plot = tilemap(MAP_STACK, :DIE; node_edge_width=4.0).plot
        @test last(segments(plot)).linewidth[] == 4.0
    end
end

@testset "hovering a Tile names it and its Leaf" begin
    plot = tilemap(MAP_STACK, :DIE; color=TEMPERATURES).plot
    @test startswith(
        mesh(plot).inspector_label[](mesh(plot), 5, nothing), "Tile 2, DIE\n/SoC/GPU/SM1"
    )
    @test startswith(mesh(plot).inspector_label[](mesh(plot), 4, nothing), "Tile 1,")
end

@testset "a Layer with no Tile draws an empty map" begin
    lone = stack_geometry([AARegion(AARect(0, 0, 1, 1))], [1], MAP_LAYERS)
    figure, axis, plot = tilemap(lone, :AMBIENT; color=[1.0])
    @test isempty(plot.plots) && !has_key(figure)
end

@testset "a Layer the chip does not have is refused, naming its Layers" begin
    @test_throws "its Layers are :DIE, :AMBIENT" tilemap(MAP_STACK, :SINK)
end

@testset "drawn into a cell of a figure, with its key beside it" begin
    figure = Makie.Figure()
    axis, plot = tilemap(figure[1, 2], MAP_STACK, :DIE; color=TEMPERATURES)
    @test axis.aspect[] isa Makie.DataAspect
    @test colorbar(figure).label[] == ""
end

@testset "from a chip, lengths in mm, and selections as groups" begin
    (; run, catalog, chip) = small_run()
    figure, axis, plot = tilemap(chip, catalog, :DIE)
    @test (axis.xlabel[], axis.ylabel[]) == ("x (mm)", "y (mm)")
    @test extrema(p[1] for p in Makie.to_value(mesh(plot).arg1)) == (0.0f0, 10.0f0)
    @test plot.name_positions[] == [Makie.Point2f(5, 5)]
    plot = tilemap(chip, catalog, :DIE; groups=[1, 2]).plot
    @test plot.map_members[] == [[1], [2]]
    @test plot.name_texts[] == ["/CORE on DIE (Tile 1)", "/CORE on DIE (Tile 2)"]
    @testset "the exact form draws in the unit it is told" begin
        points = Makie.to_value(
            mesh(tilemap(MAP_STACK, :DIE; metres_per_unit=1e-3).plot).arg1
        )
        @test extrema(p[1] for p in points) == (0.0f0, 4.0f0)
    end
end

@testset "from a run, the quantity at the moment said" begin
    (; run, catalog, chip) = small_run()
    figure, axis, plot = tilemap(run, chip, :DIE; moment=:last)
    @test plot.quantity[] === CalvanaPlots.TEMPERATURE
    @test colorbar(figure).label[] == "Temperature (°C)"
    peak = tilemap(run, chip, :DIE; moment=:peak).plot
    @test all(
        Makie.to_value(peak.tile_values)[1:4] .>= Makie.to_value(plot.tile_values)[1:4]
    )
    power = tilemap(run, chip, :DIE; moment=:average, quantity=CalvanaPlots.POWER).plot
    @test power.tile_colormap[] === :viridis
    @testset "in the engine's units, the run's values as the engine gives them" begin
        figure, _, kelvin = tilemap(run, chip, :DIE; moment=:last, units=:engine)
        @test Makie.to_value(kelvin.tile_values)[1:4] ≈
            Makie.to_value(plot.tile_values)[1:4] .+ 273.15
        @test colorbar(figure).label[] == "Temperature (K)"
    end
    @testset "power density, in W/mm²" begin
        figure, axis, density = tilemap(
            run, chip, :DIE; moment=:last, quantity=CalvanaPlots.POWER_DENSITY
        )
        @test colorbar(figure).label[] == "Power density (W/mm²)"
        watts = tilemap(run, chip, :DIE; moment=:last, quantity=CalvanaPlots.POWER).plot
        @test Makie.to_value(density.tile_values)[1:4] ≈
            Makie.to_value(watts.tile_values)[1:4] ./ 25  # each Tile is 25 mm²
    end
    @testset "a moment not among those named is refused" begin
        @test_throws "moment is :hottest" tilemap(run, chip, :DIE; moment=:hottest)
    end
    @testset "at a time, the Step ending nearest to it" begin
        # Steps of 0.5 ms: 1.2 ms is nearest the end of the second.
        at_time = tilemap(run, chip, :DIE; time=0.0012).plot
        at_step = tilemap(run, chip, :DIE; moment=2).plot
        @test Makie.to_value(at_time.tile_values) == Makie.to_value(at_step.tile_values)
        # 1.4 ms is nearer the end of the third Step, 1.5 ms, than of the second.
        nearer_later = tilemap(run, chip, :DIE; time=0.0014).plot
        @test Makie.to_value(nearer_later.tile_values) ==
            Makie.to_value(tilemap(run, chip, :DIE; moment=3).plot.tile_values)
        @test_throws "not both" tilemap(run, chip, :DIE; moment=2, time=0.0012)
        @test_throws "give a moment or a time" tilemap(run, chip, :DIE)
        @test_throws "outside the run" tilemap(run, chip, :DIE; time=1.0)
    end
    @testset "a quantity a map does not read from a run is refused" begin
        @test_throws "a map reads" tilemap(
            run, chip, :DIE; moment=:peak, quantity=CalvanaPlots.MARGIN
        )
    end
    @testset "a chip the run was not built on is refused" begin
        other = compile_chip(RUN_DESCRIPTION, RUN_FLOORPLAN).chip
        @test_throws "not the one the run was built on" tilemap(
            run, other, :DIE; moment=:peak
        )
    end
end

@testset "a value that is not finite is no value: grey, and hovered as none" begin
    plot = tilemap(MAP_STACK, :DIE; color=[45.0, Inf, 85.0]).plot
    # It took the colour at the end of the range, and was hovered as Inf.
    @test isnan(Makie.to_value(plot.tile_values)[2])
    @test endswith(mesh(plot).inspector_label[](mesh(plot), 5, nothing), "value none")
end
