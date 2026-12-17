# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

include(joinpath(@__DIR__, "..", "..", "data", "sections", "sections_setup.jl"))
include(joinpath(@__DIR__, "..", "..", "run_fixture.jl"))

using CalvanaEngine.Catalog: tiles
using CalvanaPlots: _chip_interfaces, _section_levels, _section_xrange

"""
    profile_lines(plot)

Return the points of each profile's line, in drawing order.
"""
profile_lines(plot) = [child[1][] for child in plot.plots if child isa Makie.ScatterLines]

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

# BOARD, DIE, SINK, AMBIENT
const PLOT_STACK = stack_geometry(SECTION_CHIP.chip, SECTION_CHIP.catalog)

@testset "sectionplot from a chip: the bands and Interfaces named, no profile" begin
    (; plot) = sectionplot(SECTION_CHIP.chip, SECTION_CHIP.catalog)
    # Each thickness takes the prefix that reads best for it.
    @test plot.band_names[] == ["BOARD, 2 mm", "DIE, 150 µm", "SINK, 6.9 mm"]
    @test plot.held_names[] == ["AMBIENT, held"]
    @test "interface, 20 µm" in texts(plot)
    @test "interface, 1 mm" in texts(plot)
    @test isempty(profile_lines(plot))
end

@testset "sectionplot: a profile is a dot at each band's middle, joined by height" begin
    profiles = ["centre" => [27.0, 87.0, 42.0, 45.0]]  # in °C, the plot's unit
    (; plot) = sectionplot(PLOT_STACK; profiles, quantity=CalvanaPlots.TEMPERATURE)
    levels = _section_levels(PLOT_STACK, :equal)
    middles = [(band.bottom + band.top) / 2 for band in levels.bands[1:3]]
    points = only(profile_lines(plot))
    @test [point[2] for point in points] ≈ middles
    # Drawn as given: the profiles were taken in K and converted.
    @test [point[1] for point in points] ≈ [27.0, 87.0, 42.0]
    @test plot.held_names[] == ["AMBIENT, 45 °C held"]
    @testset "in the engine's units, K throughout" begin
        kelvin = ["centre" => [300.0, 360.0, 315.0, 318.15]]
        figure, axis, plot = sectionplot(
            PLOT_STACK; profiles=kelvin, quantity=CalvanaPlots.TEMPERATURE, units=:engine
        )
        @test plot.held_names[] == ["AMBIENT, 318 K held"]
        @test axis.xlabel[] == "Temperature (K)"
        @test "60 K" in texts(plot)
    end
end

@testset "sectionplot: a Layer with no value breaks the line" begin
    profiles = ["centre" => [300.0, NaN, 315.0, 318.15]]
    (; plot) = sectionplot(PLOT_STACK; profiles)
    @test isnan(only(profile_lines(plot))[2][1])
    @test !any(contains("NaN"), texts(plot))  # no rise to or from the missing dot
    @testset "and so does a value that is not finite" begin
        # It was a dot at infinity, with a rise of Inf.
        infinite = sectionplot(PLOT_STACK; profiles=["centre" => [300.0, Inf, 315.0, 1.0]])
        @test isnan(only(profile_lines(infinite.plot))[2][1])
        @test !any(contains("Inf"), texts(infinite.plot))
    end
end

@testset "sectionplot: the rises of the first profile, off the faces between bands" begin
    profiles = ["a" => [300.0, 360.0, 315.0, 318.15], "b" => [301.0, 350.0, 314.0, 318.15]]
    interfaces = _chip_interfaces(SECTION_CHIP.chip)
    (; plot) = sectionplot(
        PLOT_STACK; profiles, interfaces, quantity=CalvanaPlots.TEMPERATURE
    )
    @test ["60 K", "45 K"] ⊆ texts(plot)
    @test !("49 K" in texts(plot))  # the second profile's
    levels = _section_levels(PLOT_STACK, :equal)
    faces = [band.top for band in levels.bands[1:2]]
    rises = only(
        child for child in plot.plots if child isa Makie.Text && "60 K" in child.text[]
    )
    @test all(point -> all(face -> !(point[2] ≈ face), faces), rises[1][])
    middles = [(band.bottom + band.top) / 2 for band in levels.bands[1:2]]
    @test first(rises[1][])[2] ≈ middles[1] + 0.75 * (middles[2] - middles[1])
    (; plot) = sectionplot(PLOT_STACK; profiles, rises=false)
    @test !("60 K" in texts(plot))
end

@testset "sectionplot: true heights" begin
    (; plot) = sectionplot(
        PLOT_STACK; heights=:thickness, profiles=["a" => [1.0, 2.0, 3.0, 4.0]]
    )
    points = only(profile_lines(plot))
    @test points[3][2] - points[2][2] ≈ (0.15 + 6.9) / 2
end

@testset "sectionplot: the axis spans the held lines, every name inside it" begin
    (; axis) = sectionplot(PLOT_STACK; profiles=["a" => [300.0, 360.0, 315.0, 318.15]])
    levels = _section_levels(PLOT_STACK, :equal)
    (ylow, yhigh) = axis.limits[][2]
    @test (ylow, yhigh) == (levels.low, levels.high)
    @test levels.held[4] < yhigh
    @test axis.limits[][1] == _section_xrange(["a" => [300.0, 360.0, 315.0]])
    @test !axis.yticksvisible[] && !axis.yticklabelsvisible[]
    @test axis.xticksvisible[] && axis.xticklabelsvisible[]
    bare = sectionplot(SECTION_CHIP.chip, SECTION_CHIP.catalog).axis
    @test !bare.xticksvisible[] && !bare.xticklabelsvisible[]  # no profile, no scale across
end

@testset "sectionplot: a held name is written inside the axis, on the stack's side" begin
    stack = stack_geometry(
        [
            AARegion(AARect(0, 0, 1, 1)),
            AARegion(AARect(0, 0, 1, 1)),
            AARegion(AARect(0, 0, 1, 1)),
        ],
        [1, 2, 3],
        [
            (name=:CASE_AIR, bottom=-1.0, thickness=1.0, fixed=true),
            (name=:DIE, bottom=0.0, thickness=0.5, fixed=false),
            (name=:AMBIENT, bottom=0.5, thickness=1.0, fixed=true),
        ],
    )
    (; plot) = sectionplot(stack)
    held = only(
        child for child in plot.plots if
        child isa Makie.Text && "CASE_AIR, held" in string.(child.text[])
    )
    @test [align[2] for align in held.align[]] == [:bottom, :top]  # below, then above
end

@testset "sectionplot: a legend of the columns, up to the style's ten" begin
    profile(n) = ["$k" => [300.0, 310.0, 305.0, 318.15] for k in 1:n]
    legends(figure) = count(block -> block isa Makie.Legend, figure.content)
    @test legends(sectionplot(PLOT_STACK; profiles=profile(2)).figure) == 1
    @test legends(sectionplot(PLOT_STACK).figure) == 0
    @test legends(sectionplot(PLOT_STACK; profiles=profile(11)).figure) == 0
    @test legends(sectionplot(PLOT_STACK; profiles=profile(11), legend=true).figure) == 1
    @test legends(sectionplot(PLOT_STACK; profiles=profile(2), legend=false).figure) == 0
    @test legends(sectionplot(PLOT_STACK; legend=true).figure) == 0  # no profile, no legend
end

@testset "sectionplot: the dots are joined in order of height, not of the stack" begin
    stack = stack_geometry(
        [AARegion(AARect(0, 0, 1, 1)), AARegion(AARect(0, 0, 1, 1))],
        [1, 2],
        [
            (name=:TOP, bottom=0.5, thickness=0.5, fixed=false),
            (name=:BOTTOM, bottom=0.0, thickness=0.5, fixed=false),
        ],
    )
    (; plot) = sectionplot(stack; profiles=["a" => [1.0, 2.0]])
    points = only(profile_lines(plot))
    @test issorted([point[2] for point in points])
    @test [point[1] for point in points] == [2.0, 1.0]
end

@testset "sectionplot: thicknesses in the unit of the thickest Layer not held" begin
    stack = stack_geometry(
        [AARegion(AARect(0, 0, 1, 1)), AARegion(AARect(0, 0, 1, 1))],
        [1, 2],
        [
            (name=:DIE, bottom=0.0, thickness=0.15, fixed=false),
            (name=:AIR, bottom=0.15, thickness=2000.0, fixed=true),
        ],
    )
    (; plot) = sectionplot(stack; metres_per_unit=1e-3)
    @test plot.band_names[] == ["DIE, 150 µm"]
end

@testset "sectionplot: a held Layer takes its value from the first profile with one" begin
    profiles = ["a" => [27.0, 87.0, 42.0, NaN], "b" => [28.0, 77.0, 41.0, 45.0]]
    (; plot) = sectionplot(PLOT_STACK; profiles, quantity=CalvanaPlots.TEMPERATURE)
    @test plot.held_names[] == ["AMBIENT, 45 °C held"]
end

@testset "sectionplot refuses a quantity that is not a Quantity, by ArgumentError" begin
    # The figure read the quantity's label first and threw a FieldError.
    @test_throws ArgumentError sectionplot(PLOT_STACK; quantity=:K)
    @test_throws ArgumentError sectionplot!(
        Makie.Axis(Makie.Figure()[1, 1]), PLOT_STACK; quantity=:K
    )
end

@testset "sectionplot from a chip: values up columns" begin
    stack = PLOT_STACK
    values = zeros(maximum(maximum(g.tiles) for g in stack))
    for (code, geometry) in enumerate(stack)
        values[geometry.tiles] .= 300.0 + 10code
    end
    (; plot) = sectionplot(
        SECTION_CHIP.chip, SECTION_CHIP.catalog; values, columns=["/S0/CORE_0", :average]
    )
    @test length(profile_lines(plot)) == 2
    @test_throws "give `values` and `columns` together" sectionplot(
        SECTION_CHIP.chip, SECTION_CHIP.catalog; values
    )
    @test_throws "give `values` and `columns` together" sectionplot(
        SECTION_CHIP.chip, SECTION_CHIP.catalog; columns=:average
    )
end

@testset "sectionplot from a run, at a moment" begin
    (; run, chip) = small_run()
    (; plot) = sectionplot(run, chip; columns=["/CORE", :hottest], moment=:last)
    @test length(profile_lines(plot)) == 2
    @test only(plot.held_names[]) == "AMBIENT, 45 °C held"
    kelvin = sectionplot(run, chip; columns=:average, moment=:last, units=:engine).plot
    @test only(kelvin.held_names[]) == "AMBIENT, 318 K held"
    @test_throws "moment is :first" sectionplot(run, chip; columns=:average, moment=:first)
    @testset "at a time, the Step ending nearest to it" begin
        at_time = sectionplot(run, chip; columns=:average, time=0.0012).plot
        at_step = sectionplot(run, chip; columns=:average, moment=2).plot
        @test profile_lines(at_time) == profile_lines(at_step)
        @test_throws "not both" sectionplot(run, chip; columns=:average, moment=2, time=0.0)
    end
end

@testset "sectionplot refuses a profile with not one value per Layer" begin
    @test_throws DimensionMismatch sectionplot(PLOT_STACK; profiles=["a" => [1.0, 2.0]])
end

@testset "sectionplot draws into a position and into an axis" begin
    figure = Makie.Figure()
    (; axis, plot) = sectionplot(figure[1, 1], SECTION_CHIP.chip, SECTION_CHIP.catalog)
    @test plot isa CalvanaPlots.SectionPlot
    again = sectionplot!(axis, SECTION_CHIP.chip, SECTION_CHIP.catalog)
    @test again isa CalvanaPlots.SectionPlot
end

@testset "sectionplot refuses an Interface joining a Layer the stack does not have" begin
    # It failed with a bare BoundsError, naming nothing.
    interfaces = [(lower=9, upper=10, thickness=0.1)]
    @test_throws "joins Layers 9 and 10, but the stack has 4" sectionplot(
        PLOT_STACK; interfaces
    )
end

@testset "sectionplot refuses Interfaces given with a chip, which has its own" begin
    # They were overwritten by the chip's, silently.
    @test_throws "a chip gives its own Interfaces" sectionplot(
        SECTION_CHIP.chip, SECTION_CHIP.catalog; interfaces=[]
    )
end

@testset "sectionplot! into an axis, with no Interface and no held Layer" begin
    # Makie's hlines with no line failed when the axis worked out its limits.
    stack = stack_geometry(
        [AARegion(AARect(0, 0, 1, 1))],
        [1],
        [(name=:DIE, bottom=0.0, thickness=0.5, fixed=false)],
    )
    axis = Makie.Axis(Makie.Figure()[1, 1])
    sectionplot!(axis, stack)
    Makie.reset_limits!(axis)
    @test all(isfinite, axis.finallimits[].widths)
end

@testset "sectionplot: a wrong legend is refused with no profile too" begin
    @test_throws "legend is :yes; expected true, false or nothing" sectionplot(
        PLOT_STACK; legend=:yes
    )
end
