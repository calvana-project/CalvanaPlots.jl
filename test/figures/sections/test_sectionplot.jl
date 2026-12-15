# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

include(joinpath(@__DIR__, "..", "..", "data", "sections", "sections_setup.jl"))
include(joinpath(@__DIR__, "..", "..", "run_fixture.jl"))

using CalvanaEngine.Catalog: tiles
using CalvanaPlots: _chip_interfaces, _section_levels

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

const PLOT_STACK = stack_geometry(SECTION_CHIP.chip, SECTION_CHIP.catalog)  # BOARD DIE SINK AMBIENT

@testset "sectionplot from a chip: the bands and Interfaces named, no profile" begin
    (; plot) = sectionplot(SECTION_CHIP.chip, SECTION_CHIP.catalog)
    @test plot.band_names[] == ["BOARD, 2 mm", "DIE, 0.15 mm", "SINK, 6.9 mm"]
    @test plot.held_names[] == ["AMBIENT, held"]
    @test "interface, 0.02 mm" in texts(plot)
    @test "interface, 1 mm" in texts(plot)
    @test isempty(profile_lines(plot))
end

@testset "sectionplot: a profile is a dot at each band's middle, joined by height" begin
    profiles = ["centre" => [300.0, 360.0, 315.0, 318.15]]
    (; plot) = sectionplot(PLOT_STACK; profiles, quantity=CalvanaPlots.TEMPERATURE)
    levels = _section_levels(PLOT_STACK, :equal)
    middles = [(band.bottom + band.top) / 2 for band in levels.bands[1:3]]
    points = only(profile_lines(plot))
    @test [point[2] for point in points] ≈ middles
    @test [point[1] for point in points] ≈ [300.0, 360.0, 315.0] .- 273.15
    @test plot.held_names[] == ["AMBIENT, 45 °C held"]
end

@testset "sectionplot: a Layer with no value breaks the line" begin
    profiles = ["centre" => [300.0, NaN, 315.0, 318.15]]
    (; plot) = sectionplot(PLOT_STACK; profiles)
    @test isnan(only(profile_lines(plot))[2][1])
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
    @test_throws "moment is :first" sectionplot(run, chip; columns=:average, moment=:first)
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
