# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using CalvanaEngine.Geometry: AARect, AARegion
using LinearAlgebra: cross, dot
using Makie: Makie, LScene

include(joinpath(@__DIR__, "..", "..", "run_fixture.jl"))

const BOX_LAYERS = [
    (name=:DIE, bottom=0.5, thickness=0.7, fixed=false),
    (name=:AMBIENT, bottom=1.2, thickness=1.0, fixed=true),
]
const BOX_REGIONS = [
    AARegion(AARect(0, 0, 2, 1)), AARegion(AARect(3, 0, 5, 4)), AARegion(AARect(0, 0, 5, 4))
]

@testset "the mesh of a Layer's boxes" begin
    die = first(stack_geometry(BOX_REGIONS, [1, 1, 2], BOX_LAYERS))
    rects = CalvanaPlots._inset_rects(die, 0)
    no_shift = fill((0.0, 0.0), length(rects))
    points = CalvanaPlots._box_points(
        rects, no_shift, die.bottom, die.bottom + die.thickness
    )
    faces = CalvanaPlots._box_faces(length(rects))

    @test length(points) == 24 * length(die.rects)
    @test size(faces) == (12 * length(die.rects), 3)
    @test extrema(p[3] for p in points) == (0.5f0, 1.2f0)
    @testset "box $box covers rectangle $box, and nothing else" for (box, rect) in
                                                                    enumerate(die.rects)
        corners = points[(24 * (box - 1) + 1):(24 * box)]
        @test extrema(p[1] for p in corners) == (rect.west, rect.east)
        @test extrema(p[2] for p in corners) == (rect.south, rect.north)
    end
    @testset "every triangle faces out of its box" begin
        for (row, triangle) in enumerate(eachrow(faces))
            box = (row - 1) ÷ 12 + 1
            centre = sum(points[(24 * (box - 1) + 1):(24 * box)]) / 24
            a, b, c = points[triangle]
            @test dot(cross(b - a, c - a), (a + b + c) / 3 - centre) > 0
        end
    end
end

@testset "stackplot3d" begin
    stack = stack_geometry(BOX_REGIONS, [1, 1, 2], BOX_LAYERS)
    figure, scene, plot = stackplot3d(stack)

    @test scene isa LScene
    @test length(meshes(plot)) == length(stack)
    @testset "a Layer held at a fixed temperature is hidden unless asked for" begin
        @test [mesh.visible[] for mesh in meshes(plot)] == [true, false]
        plot.show_fixed = true
        @test all(mesh.visible[] for mesh in meshes(plot))
    end
    @testset "a change of colour reaches every mesh" begin
        plot.color = :blue
        @test all(mesh.color[] == Makie.to_color(:blue) for mesh in meshes(plot))
    end
    @testset "draws into an existing scene, in the colour given" begin
        other = LScene(figure[1, 2])
        red = stackplot3d!(other, stack; color=:red, show_fixed=true)
        @test all(mesh.visible[] for mesh in meshes(red))
        @test all(mesh.color[] == Makie.to_color(:red) for mesh in meshes(red))
    end
end

@testset "a Layer with no Tiles no longer breaks stackplot3d" begin
    with_empty = [BOX_LAYERS; (name=:EMPTY, bottom=2.2, thickness=1.0, fixed=false)]
    stack = stack_geometry(BOX_REGIONS, [1, 1, 2], with_empty)
    @test isempty(last(stack).rects)
    empty_plot = stackplot3d(stack; show_fixed=true).plot
    @test length(meshes(empty_plot)) == 2  # DIE and AMBIENT; EMPTY draws nothing
end

@testset "stackplot3d coloured by a value per Tile" begin
    stack = stack_geometry(BOX_REGIONS, [1, 1, 2], BOX_LAYERS)
    figure, scene, plot = stackplot3d(stack; color=[50.0, 90.0])
    die = meshes(plot)[1]

    @testset "each box takes its Tile's value on all its vertices" begin
        @test die.color[] == [fill(50.0f0, 24); fill(90.0f0, 24)]
    end
    @testset "values per state leave the Boundary Tile without a value" begin
        @test all(isnan, meshes(plot)[2].color[])
    end
    @testset "every Layer shares one range, which follows the attributes live" begin
        plot.color = [50.0, 90.0, 25.0]
        plot.show_fixed = true
        @test all(mesh.colorrange[] == Float32[25, 90] for mesh in meshes(plot))
        plot.quantity = CalvanaPlots.TEMPERATURE
        @test die.colorrange[] == Float32[0, 120]
        # The values were taken in K and converted; a view now works in one system.
        celsius = [50.0, 90.0, 25.0]
        plot.color = celsius  # in °C, the plot's unit, drawn as given
        @test die.color[] ≈ [fill(50.0f0, 24); fill(90.0f0, 24)]
        @test celsius == [50.0, 90.0, 25.0]  # the caller's vector is left as it was
        plot.units = :engine
        @test die.colorrange[] ≈ Float32[273.15, 393.15]  # the style's range, in K
        plot.color = celsius .+ 273.15
        @test die.color[] ≈ [fill(323.15f0, 24); fill(363.15f0, 24)]
        plot.units = :plot
        plot.color = celsius
        plot.relative = true
        @test die.colorrange[] == Float32[25, 90]
        plot.colorrange = (0, 200)
        @test die.colorrange[] == Float32[0, 200]
    end
    @testset "a colour bar follows the plot" begin
        @test Makie.Colorbar(figure[1, 2], plot).limits[] == [0.0, 200.0]
    end
    @testset "refuses a vector with neither one value per Tile nor per state" begin
        # Makie wraps an error raised in its compute graph; the message is what survives.
        @test_throws "expected 3 values, one per Tile, or 2, one per state" stackplot3d(
            stack; color=[1.0]
        )
    end
    @testset "refuses a change from values to one colour, asking for a new plot" begin
        @test_throws "make a new plot" (plot.color = :red)
    end
end

@testset "a quantity set later as a Symbol is refused where it is resolved" begin
    # A plot in a scene of the caller's, with no colour bar: the key's colour bar resolves
    # the colours as soon as a value is set, which would raise the error there instead.
    stack = stack_geometry(BOX_REGIONS, [1, 1, 2], BOX_LAYERS)
    plot = stackplot3d!(LScene(Makie.Figure()[1, 1]), stack; color=[1.0, 2.0])
    plot.quantity = :temperature
    @test_throws "expected a Quantity" Makie.to_value(plot.tile_colorrange)
end

@testset "stackplot3d arranges the view live" begin
    stack = stack_geometry(BOX_REGIONS, [1, 1, 2], BOX_LAYERS)
    figure, scene, plot = stackplot3d(stack; show_fixed=true)
    die, air = meshes(plot)
    vertices(mesh) = Makie.GeometryBasics.coordinates(mesh[1][])
    heights(mesh) = extrema(point[3] for point in vertices(mesh))

    @testset "explode opens a gap above each Layer" begin
        plot.explode = 2.0
        @test heights(die) == (0.5f0, 1.2f0)
        @test heights(air) == (3.2f0, 4.2f0)
        plot.explode = 0.0
    end
    @testset "inverted draws the stack upside down, the air lowest" begin
        plot.inverted = true
        @test heights(die) == (-1.2f0, -0.5f0)
        @test heights(air) == (-2.2f0, -1.2f0)
        plot.inverted = false
    end
    @testset "a hidden Layer is not drawn, and leaves the colour range" begin
        plot.hidden = [:DIE]
        @test !die.visible[] && air.visible[]
        plot.hidden = Symbol[]
    end
    @testset "inset shrinks every Tile alike" begin
        plot.inset = 1.0  # 9/64 of the shortest side, 1 here
        @test extrema(point[1] for point in vertices(die)[1:24]) == (0.140625f0, 1.859375f0)
        # A value set after the plot is made is checked when the plot next resolves it.
        plot.inset = 2.0
        @test_throws "expected 0 to 1" Makie.to_value(plot.inset_length)
        plot.inset = 0.0
        @test Makie.to_value(plot.inset_length) == 0
    end
    @testset "with no groups, radial moves each Tile away from the centre, or a Tile" begin
        plot.radial = 1.0
        @test Makie.to_value(plot.tile_shifts)[1] != (0.0, 0.0)
        plot.radial_centre = 1
        @test Makie.to_value(plot.tile_shifts)[1] == (0.0, 0.0)
        @test Makie.to_value(plot.tile_shifts)[2] == (3.0, 1.5)
        plot.radial, plot.radial_centre = 0.0, nothing
    end
    @testset "radial moves each group away from the centre, as one" begin
        plot.groups = [1, 2, 0]
        plot.radial = 1.0
        plot.radial_centre = 1
        # The centre's own group stays where it was.
        @test extrema(point[1] for point in vertices(die)[1:24]) == (0.0f0, 2.0f0)
        @test extrema(point[1] for point in vertices(die)[25:48]) == (6.0f0, 8.0f0)
        plot.groups = [1, 2]
        @test_throws "expected one per Tile" Makie.to_value(plot.tile_shifts)
    end
end

@testset "stackplot3d draws edges, group outlines and names" begin
    stack = stack_geometry(BOX_REGIONS, [1, 1, 2], BOX_LAYERS)
    figure, scene, plot = stackplot3d(stack)
    lines = filter(child -> child isa Makie.LineSegments, plot.plots)
    die_edges, die_groups = lines[1], lines[3]  # the halo is lines[2]
    names = only(filter(child -> child isa Makie.Text, plot.plots))

    @testset "the edges of each Tile, on its top and bottom faces" begin
        @test length(die_edges[1][]) == 2 * 2 * 8  # two faces, two rectangles, four sides
        @test Set(point[3] for point in die_edges[1][]) == Set([0.5f0, 1.2f0])
    end
    @testset "the edges follow the inset" begin
        plot.inset = 1.0
        @test minimum(point[1] for point in die_edges[1][]) == 0.140625f0
        plot.inset = 0.0
    end
    @testset "no groups, no outlines and no names" begin
        @test isempty(die_groups[1][]) && isempty(names[1][])
    end
    @testset "each group is outlined just inside its boundary, in its own colour" begin
        plot.groups = [1, 2, 0]
        plot.group_names = ["one", "two"]
        @test length(die_groups[1][]) == 2 * 2 * 8
        @test lines[2][1][] == die_groups[1][]  # its halo runs under it
        @test minimum(point[1] for point in die_groups[1][]) == 0.125f0  # half the inset
        palette = CalvanaPlots._group_colors()
        @test unique(die_groups.color[]) == palette[1:2]
    end
    @testset "each group's name sits at its centre, on its top face" begin
        @test names.text[] == ["one", "two"]
        @test names[1][][1] ≈ Makie.Point3f(1, 0.5, 1.2)
        plot.show_names = false
        @test !names.visible[]
    end
end

@testset "hovering names the Tile, and a selection is outlined" begin
    stack = stack_geometry(BOX_REGIONS, [1, 1, 2], BOX_LAYERS; leaves=["/A", "/B", nothing])
    figure, scene, plot = stackplot3d(stack; color=[50.0, 90.0])
    die = first(meshes(plot))
    lines = filter(child -> child isa Makie.LineSegments, plot.plots)

    @testset "a vertex of the second box names the second Tile" begin
        label = die.inspector_label[](die, 25, nothing)
        @test label == "Tile 2, DIE\n/B\nvalue 90"
    end
    @testset "a Tile with no value or no Leaf says so" begin
        @test CalvanaPlots._tile_label(last(stack), 1, [50.0, 90.0, NaN], nothing) ==
            "Tile 3, AMBIENT\nno Leaf\nvalue none"
        @test CalvanaPlots._tile_label(last(stack), 1, nothing, nothing) ==
            "Tile 3, AMBIENT\nno Leaf"
    end
    @testset "a value of a quantity is named, in the unit shown" begin
        @test CalvanaPlots._tile_label(
            first(stack), 2, [50.0, 90.0, NaN], CalvanaPlots.TEMPERATURE
        ) == "Tile 2, DIE\n/B\nTemperature 90.00 °C"
        @test CalvanaPlots._tile_label(
            last(stack), 1, [50.0, 90.0, NaN], CalvanaPlots.TEMPERATURE
        ) == "Tile 3, AMBIENT\nno Leaf\nTemperature none"
        plot.color = [50.0, 90.0]
        plot.quantity = CalvanaPlots.TEMPERATURE
        @test die.inspector_label[](die, 25, nothing) ==
            "Tile 2, DIE\n/B\nTemperature 90.00 °C"
    end
    @testset "the lines and names leave the hover to the Tiles below" begin
        @test !any(line.inspectable[] for line in lines)
    end
    @testset "the selected Tiles are outlined, on their top faces" begin
        selection_lines = lines[4]
        @test isempty(selection_lines[1][])
        plot.selection = [2]
        @test length(selection_lines[1][]) == 2 * 2 * 4
        @test Set(point[3] for point in selection_lines[1][]) == Set([0.5f0, 1.2f0])
        @test selection_lines.color[] == Makie.to_color(:red)
    end
end

@testset "stackplot3d refuses a wrong value in the call that gives it, as documented" begin
    stack = stack_geometry(BOX_REGIONS, [1, 1, 2], BOX_LAYERS)
    @test_throws DimensionMismatch stackplot3d(stack; color=[1.0])
    @test_throws "expected a Quantity" stackplot3d(
        stack; color=[1.0, 2.0], quantity=:temperature
    )
    # A vector of names is categories, one per Tile, as on a map: it was refused.
    @test_throws DimensionMismatch stackplot3d(stack; color=[:red, :blue])
    @test_throws "units is :si" stackplot3d(stack; color=[1.0, 2.0], units=:si)
    @test_throws ArgumentError stackplot3d(stack; inset=-0.5)
    @test_throws ArgumentError stackplot3d(stack; hidden=:DIE)
    @test_throws DimensionMismatch stackplot3d(stack; groups=[1])
    @test_throws ArgumentError stackplot3d(stack; groups=[1, 2, 0], radial_centre=5)
    @test_throws ArgumentError stackplot3d(stack; couplings=[(1, 9)])
end

@testset "stackplot3d keeps each refusal two-sided" begin
    stack = stack_geometry(BOX_REGIONS, [1, 1, 2], BOX_LAYERS)
    one_colour = stackplot3d(stack).plot
    @testset "one colour cannot become a vector of values" begin
        one_colour.color = [1.0, 2.0]
        @test_throws "was one colour when the plot was made and cannot become a vector " *
            "of values" Makie.to_value(one_colour.tile_values)
        one_colour.color = :gray75
    end
    @testset "values cannot become categories" begin
        # In a scene of the caller's, with no colour bar, as above.
        by_value = stackplot3d!(LScene(Makie.Figure()[1, 1]), stack; color=[1.0, 2.0])
        by_value.color = [:a, :b, :c]
        @test_throws "cannot become a vector of categories" Makie.to_value(
            by_value.tile_values
        )
    end
    @testset "a negative inset is refused, as one above 1 is" begin
        one_colour.inset = -0.5
        @test_throws "expected 0 to 1" Makie.to_value(one_colour.inset_length)
        one_colour.inset = 0.0
    end
end

@testset "stackplot3d draws what each attribute asks" begin
    stack = stack_geometry(BOX_REGIONS, [1, 1, 2], BOX_LAYERS; leaves=["/A", "/B", nothing])
    figure, scene, plot = stackplot3d(stack; color=[50.0, 90.0, 25.0], show_fixed=true)
    die = first(meshes(plot))
    lines = filter(child -> child isa Makie.LineSegments, plot.plots)

    @testset "a hidden Layer leaves the colour range, not only the view" begin
        plot.relative = true
        plot.hidden = [:AMBIENT]
        @test die.colorrange[] == Float32[50, 90]
        plot.hidden = Symbol[]
        @test die.colorrange[] == Float32[25, 90]
    end
    @testset "a Tile with no value takes nan_color" begin
        plot.nan_color = :red
        @test all(mesh.nan_color[] == Makie.to_color(:red) for mesh in meshes(plot))
    end
    @testset "the last vertex of a box still names its own Tile" begin
        @test CalvanaPlots._box_of(24) == 1
        @test CalvanaPlots._box_of(25) == 2
        @test startswith(die.inspector_label[](die, 24, nothing), "Tile 1,")
    end
    @testset "the selection's outline follows the inset" begin
        plot.inset = 1.0
        plot.selection = [1]
        selection_lines = lines[4]
        @test minimum(point[1] for point in selection_lines[1][]) == 0.140625f0
        plot.inset = 0.0
        plot.selection = Int[]
    end
    @testset "the names draw over everything" begin
        names = only(filter(child -> child isa Makie.Text, plot.plots))
        @test names.overdraw[]
    end
    @testset "show_couplings hides the selected lines too" begin
        plot.couplings = [(1, 3)]
        plot.selection = [1]
        coupling_lines = lines[(end - 1):end]
        plot.show_couplings = false
        @test all(line -> !line.visible[], coupling_lines)
    end
end

@testset "the ninth group takes the style's ninth colour" begin
    nine = [AARegion(AARect(2k, 0, 2k + 1, 1)) for k in 0:8]
    stack = stack_geometry(nine, fill(1, 9), BOX_LAYERS[1:1])
    plot = stackplot3d(stack; groups=collect(1:9)).plot
    group_lines = filter(child -> child isa Makie.LineSegments, plot.plots)[3]
    # Each group's outline is four pieces, two points each, on two faces: the ninth group's
    # first point on the top face is point 8 × 8 + 1.
    @test group_lines.color[][8 * 8 + 1] == CalvanaPlots._group_colors()[9]
end

@testset "a group's name sits on the highest top face that holds it" begin
    regions = [AARegion(AARect(0, 0, 2, 2)), AARegion(AARect(0, 0, 2, 2))]
    layers = [
        (name=:DIE, bottom=0.0, thickness=0.5, fixed=false),
        (name=:SINK, bottom=0.5, thickness=2.0, fixed=false),
    ]
    plot = stackplot3d(
        stack_geometry(regions, [1, 2], layers); groups=[1, 1], group_names=["both"]
    ).plot
    names = only(filter(child -> child isa Makie.Text, plot.plots))
    @test names[1][][1][3] == 2.5f0
end

@testset "a quantity's colormap comes from the style, and one given wins" begin
    stack = stack_geometry(BOX_REGIONS, [1, 1, 2], BOX_LAYERS)
    values = [85.0, 57.0, 27.0]
    colormap(plot) = first(meshes(plot)).colormap[]
    @test colormap(
        stackplot3d(stack; color=values, quantity=CalvanaPlots.TEMPERATURE).plot
    ) === :turbo
    @test colormap(stackplot3d(stack; color=values, quantity=CalvanaPlots.MARGIN).plot) ===
        :RdBu
    @test colormap(stackplot3d(stack; color=values).plot) === :viridis
    given = stackplot3d(stack; color=values, quantity=CalvanaPlots.MARGIN, colormap=:magma)
    @test colormap(given.plot) === :magma
end

@testset "a Tile with no value is the style's light grey, by default" begin
    stack = stack_geometry(BOX_REGIONS, [1, 1, 2], BOX_LAYERS)
    plot = stackplot3d(stack; color=[NaN, 1.0, 2.0]).plot
    @test all(mesh.nan_color[] == Makie.to_color(:gray75) for mesh in meshes(plot))
end

@testset "a 3D view of categories takes the group colours as a map does" begin
    stack = stack_geometry(BOX_REGIONS, [1, 1, 2], BOX_LAYERS; leaves=["/A", "/B", nothing])
    colors = CalvanaPlots._group_colors()
    figure, scene, plot = stackplot3d(stack; color=[:VDD_GPU, :VDD_CPU, nothing])
    die = first(meshes(plot))
    @testset "sorted by name, a Tile in none in the no-value grey" begin
        @test die.color[][1] == colors[2] && die.color[][25] == colors[1]
        @test Makie.to_value(plot.tile_colors)[3] == Makie.to_color(:gray75)
        @test Makie.to_value(plot.tile_values) === nothing
    end
    @testset "an order given wins, and the colours follow it live" begin
        plot.categories = [:VDD_GPU]
        @test die.color[][1] == colors[1]
    end
    @testset "hovering names the category" begin
        @test die.inspector_label[](die, 25, nothing) == "Tile 2, DIE\n/B\ncategory VDD_CPU"
    end
    @testset "the same categories take the same colours on a map" begin
        drawn = tilemap(stack, :DIE; color=[:VDD_GPU, :VDD_CPU, nothing]).plot
        @test Makie.to_value(drawn.tile_colors)[1:2] == colors[[2, 1]]
    end
end

blocks(figure, T) = filter(block -> block isa T, figure.content)

@testset "stackplot3d's key: a colour bar for values, a legend for categories" begin
    stack = stack_geometry(BOX_REGIONS, [1, 1, 2], BOX_LAYERS)
    @testset "values: a colour bar labelled by the quantity, reading the plot" begin
        # The figure form placed no key: a colour bar was the caller's to add.
        figure, scene, plot = stackplot3d(
            stack; color=[50.0, 90.0], quantity=CalvanaPlots.TEMPERATURE
        )
        @test scene isa LScene
        bar = only(blocks(figure, Makie.Colorbar))
        @test bar.label[] == "Temperature (°C)"
        @test Tuple(bar.limits[]) == (0.0, 120.0)
        plot.relative = true
        @test Tuple(bar.limits[]) == (50.0, 90.0)
        @test isempty(blocks(figure, Makie.Legend))
    end
    @testset "categories: a legend in the order they take colours" begin
        figure, scene, plot = stackplot3d(stack; color=[:b, :a, nothing])
        legend = only(blocks(figure, Makie.Legend))
        @test [entry.label[] for entry in last(only(legend.entrygroups[]))] == ["a", "b"]
        @test isempty(blocks(figure, Makie.Colorbar))
        @testset "legend=false shows none" begin
            figure, _, _ = stackplot3d(stack; color=[:b, :a, nothing], legend=false)
            @test isempty(blocks(figure, Makie.Legend))
        end
    end
    @testset "a longer legend, shown, stands below the scene, across" begin
        count = CalvanaPlots._STYLE.legend_max_entries + 2
        row = stack_geometry(
            [AARegion(AARect(k, 0, k + 1, 1)) for k in 1:count],
            fill(1, count),
            [(name=:DIE, bottom=0.0, thickness=0.1, fixed=false)],
        )
        figure, scene, _ = stackplot3d(row; color=Symbol.("c", 1:count), legend=true)
        laid_out(figure)
        legend = only(blocks(figure, Makie.Legend))
        @test legend.orientation[] == :horizontal
        legend_top = drawn_area(legend).origin[2] + drawn_area(legend).widths[2]
        @test legend_top <= drawn_area(scene).origin[2]
        @test drawn_area(legend).widths[1] <= drawn_area(scene).widths[1]
    end
    @testset "one colour: no key" begin
        figure, _, _ = stackplot3d(stack)
        @test isempty(blocks(figure, Makie.Colorbar)) &&
            isempty(blocks(figure, Makie.Legend))
    end
    @testset "in a cell of a figure, beside the scene there" begin
        figure = Makie.Figure()
        scene, plot = stackplot3d(figure[1, 2], stack; color=[1.0, 2.0])
        @test scene isa LScene && plot isa CalvanaPlots.StackPlot3D
        @test length(blocks(figure, Makie.Colorbar)) == 1
    end
    @testset "from a chip and its catalog, as from its Layers" begin
        (; chip, catalog) = compile_chip(RUN_DESCRIPTION, RUN_FLOORPLAN)
        figure, scene, plot = stackplot3d(chip, catalog; color=:gray50)
        @test scene isa LScene && isempty(blocks(figure, Makie.Colorbar))
    end
end

@testset "stackplot3d! updates the key of a scene a figure made, never a caller's" begin
    stack = stack_geometry(BOX_REGIONS, [1, 1, 2], BOX_LAYERS)
    @testset "a scene of the caller's gets no key" begin
        figure = Makie.Figure()
        scene = LScene(figure[1, 1])
        stackplot3d!(scene, stack; color=[1.0, 2.0])
        @test isempty(blocks(figure, Makie.Colorbar))
    end
    @testset "a scene a figure made gets the key of what is drawn there" begin
        figure, scene, _ = stackplot3d(stack)
        @test isempty(blocks(figure, Makie.Colorbar))
        stackplot3d!(scene, stack; color=[1.0, 2.0], quantity=CalvanaPlots.POWER)
        @test only(blocks(figure, Makie.Colorbar)).label[] == "Power (W)"
    end
    @testset "a wrong legend is refused before anything is drawn" begin
        figure, scene, _ = stackplot3d(stack)
        drawn = length(scene.scene.plots)
        @test_throws "legend is :yes" stackplot3d!(scene, stack; legend=:yes)
        @test length(scene.scene.plots) == drawn
    end
end
