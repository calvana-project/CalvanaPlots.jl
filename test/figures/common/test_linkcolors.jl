# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using CalvanaPlots: POWER, TEMPERATURE, MARGIN

# Two die Tiles side by side.
const LINK_STACK = stack_geometry(
    [AARegion(AARect(0, 0, 1, 1)), AARegion(AARect(1, 0, 2, 1))],
    [1, 1],
    [(name=:DIE, bottom=0.0, thickness=0.1, fixed=false)],
)

map_of(values; kwargs...) = tilemap(LINK_STACK, :DIE; color=values, kwargs...).plot

@testset "linked maps span the values of them all, their colour bars agreeing" begin
    a, b = map_of([1.0, 2.0]; quantity=POWER), map_of([3.0, 6.0]; quantity=POWER)
    # Each spanned its own values: (1, 2) and (3, 6).
    @test linkcolors!(a, b) === nothing
    @test a.tile_colorrange[] == b.tile_colorrange[] == (1.0, 6.0)
    @testset "kept as any of them changes" begin
        b.color = [3.0, 9.0]
        @test a.tile_colorrange[] == (1.0, 9.0)
        a.color = [-1.0, 2.0]
        @test b.tile_colorrange[] == (-1.0, 9.0)
    end
end

@testset "a linked range keeps each plot's rule over the values of them all" begin
    @testset "a margin stays centred on zero" begin
        a, b = map_of([-2.0, 1.0]; quantity=MARGIN), map_of([4.0, 3.0]; quantity=MARGIN)
        linkcolors!(a, b)
        @test a.tile_colorrange[] == (-4.0, 4.0)
    end
    @testset "a fixed range is unchanged, unless relative" begin
        a, b = map_of([45.0, 50.0]; quantity=TEMPERATURE),
        map_of([60.0, 85.0]; quantity=TEMPERATURE)
        linkcolors!(a, b)
        @test a.tile_colorrange[] == (0.0, 120.0)
        a.relative = true
        @test a.tile_colorrange[] == (45.0, 85.0)
    end
    @testset "a range given wins for its plot, its values counting for the others" begin
        a, b = map_of([1.0, 2.0]; colorrange=(0, 10)), map_of([3.0, 6.0])
        linkcolors!(a, b)
        @test a.tile_colorrange[] == (0.0, 10.0)
        @test b.tile_colorrange[] == (1.0, 6.0)
    end
end

@testset "a map, a 3D view and lanes link alike" begin
    view3d = stackplot3d(LINK_STACK; color=[10.0, 20.0], quantity=POWER).plot
    lanes = laneplot(
        ["core0"],
        [0.0],
        [2.0],
        ["fft"];
        background=([0.0, 1.0, 2.0], [0.5 30.0]),
        quantity=POWER,
    )
    linkcolors!(map_of([1.0, 2.0]; quantity=POWER), view3d, lanes.plot)
    @test view3d.tile_colorrange[] == (0.5, 30.0)
    @test lanes.plot.lane_colorrange[] == (0.5, 30.0)
    bar = CalvanaPlots._key_piece(lanes.axis, Makie.Colorbar)
    @test Tuple(bar.limits[]) == (0.5, 30.0)  # the lanes' colour bar follows the link
end

@testset "a plot of categories adds no values" begin
    a, named = map_of([1.0, 2.0]), map_of([:x, :y])
    linkcolors!(a, named)
    @test a.tile_colorrange[] == (1.0, 2.0)
end

@testset "plots of other quantities, or other units, are refused" begin
    @test_throws "linked plots show one quantity in one system of units; these show " *
        "Power in W and Temperature in °C" linkcolors!(
        map_of([1.0, 2.0]; quantity=POWER), map_of([1.0, 2.0]; quantity=TEMPERATURE)
    )
    @test_throws "Temperature in °C and Temperature in K" linkcolors!(
        map_of([1.0, 2.0]; quantity=TEMPERATURE),
        map_of([300.0, 310.0]; quantity=TEMPERATURE, units=:engine),
    )
    @test_throws MethodError linkcolors!(timeplot([0.0, 1.0], [1.0, 2.0]).plot)
end
