# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using CalvanaEngine.Geometry: AARect, AARegion

const PLACEMENT_LAYERS = [
    (name=:DIE, bottom=0.0, thickness=0.1, fixed=false),
    (name=:SINK, bottom=0.1, thickness=5.0, fixed=false),
    (name=:AMBIENT, bottom=5.1, thickness=1.0, fixed=true),
]

@testset "drawn levels" begin
    die_regions = [
        AARegion(AARect(0, 0, 2, 2)),
        AARegion(AARect(0, 0, 4, 4)),
        AARegion(AARect(0, 0, 4, 4)),
    ]
    stack = stack_geometry(die_regions, [1, 2, 3], PLACEMENT_LAYERS)
    levels(blend, explode) = CalvanaPlots._drawn_levels(stack, blend, explode)
    bottoms(blend, explode) = [level.bottom for level in levels(blend, explode)]
    thicknesses(blend) = [level.thickness for level in levels(blend, 0)]

    @testset "blend 0 draws the true stack" begin
        @test bottoms(0, 0) ≈ [0.0, 0.1, 5.1]
        @test thicknesses(0) ≈ [0.1, 5.0, 1.0]
    end
    @testset "blend 1 draws every Layer at the mean, each on the one below" begin
        mean = (0.1 + 5.0 + 1.0) / 3
        @test thicknesses(1) ≈ fill(mean, 3)
        @test bottoms(1, 0) ≈ [0.0, mean, 2 * mean]
    end
    @testset "blend keeps the order of thicknesses" begin
        @test issorted(thicknesses(0.5)[1:2])
    end
    @testset "explode opens the same gap above each Layer" begin
        @test bottoms(0, 1) ≈ [0.0, 1.1, 7.1]
    end
    @testset "a Layer hung below the Datum is drawn below, and the Datum rests on it" begin
        hung = [
            (name=:BASE, bottom=-1.0, thickness=1.0, fixed=false),
            (name=:DIE, bottom=0.0, thickness=0.1, fixed=false),
        ]
        two = stack_geometry(die_regions[1:2], [2, 1], hung)
        bottoms = [level.bottom for level in CalvanaPlots._drawn_levels(two, 0, 1)]
        @test bottoms ≈ [-1.0, 1.0]
    end
end

@testset "insets" begin
    @testset "the largest inset leaves the smallest rectangle most of its width" begin
        stack = stack_geometry([AARegion(AARect(0, 0, 2, 1))], [1], PLACEMENT_LAYERS[1:1])
        @test CalvanaPlots._largest_inset(stack) == 9 / 64
        @test CalvanaPlots._largest_inset(
            stack_geometry(AARegion[], Int[], PLACEMENT_LAYERS)
        ) == 0.0
    end
    @testset "a Tile of several rectangles shrinks as one, with no gap inside" begin
        l_shape = AARegion([AARect(0, 0, 2, 1), AARect(0, 1, 1, 2)])
        square = AARegion(AARect(3, 0, 5, 2))
        geometry = first(stack_geometry([l_shape, square], [1, 1], PLACEMENT_LAYERS[1:1]))
        # The L shape is held as its canonical rectangles: a column and the piece east of
        # it.
        @test geometry.rects[1:2] == [AARect(0, 0, 1, 2), AARect(1, 0, 2, 1)]
        column, piece, square_inset = CalvanaPlots._inset_rects(geometry, 0.1)
        @test column.east == piece.west == 1.0  # the side the two share stays where it was
        @test (column.west, column.south, column.north) == (0.1, 0.1, 1.9)
        @test (piece.south, piece.east, piece.north) == (0.1, 1.9, 0.9)
        @test (
            square_inset.west, square_inset.south, square_inset.east, square_inset.north
        ) == (3.1, 0.1, 4.9, 1.9)
    end
end

@testset "group shifts" begin
    regions = [
        AARegion(AARect(0, 0, 2, 2)),
        AARegion(AARect(4, 0, 6, 2)),
        AARegion(AARect(8, 0, 10, 2)),
    ]
    stack = stack_geometry(regions, [1, 1, 1], PLACEMENT_LAYERS[1:1])
    shifts(groups, centre) = CalvanaPlots._group_shifts(stack, groups, 1.0, centre)

    @testset "away from the chip's centre, a group as one" begin
        @test shifts([1, 0, 2], nothing) == [(-4.0, 0.0), (0.0, 0.0), (4.0, 0.0)]
        @test shifts([1, 1, 2], nothing) == [(-2.0, 0.0), (-2.0, 0.0), (4.0, 0.0)]
    end
    @testset "away from the group chosen, which stays" begin
        @test shifts([1, 2, 3], 1) == [(0.0, 0.0), (4.0, 0.0), (8.0, 0.0)]
    end
    @testset "refuses a centre that is no group, and groups of the wrong length" begin
        @test_throws "explode centre 4 is no group" shifts([1, 2, 3], 4)
        @test_throws DimensionMismatch shifts([1, 2], nothing)
    end
end

@testset "insets keep Tiles that touch apart" begin
    two = stack_geometry(
        [AARegion(AARect(0, 0, 1, 1)), AARegion(AARect(1, 0, 2, 1))],
        [1, 1],
        PLACEMENT_LAYERS[1:1],
    )
    left, right = CalvanaPlots._inset_rects(first(two), 0.1)
    @test (left.east, right.west) == (0.9, 1.1)
end

@testset "rectangles meeting at a corner do not lie against each other" begin
    @test !CalvanaPlots._against(AARect(0, 0, 1, 1), AARect(1, 1, 2, 2), :east)
end

@testset "a Layer rests on the one below despite rounding" begin
    layers = [
        (name=:A, bottom=0.0, thickness=0.1, fixed=false),
        (name=:B, bottom=0.1, thickness=0.2, fixed=false),
        (name=:C, bottom=0.3, thickness=1.0, fixed=false),  # B's top is 0.30000000000000004
    ]
    square = AARegion(AARect(0, 0, 1, 1))
    stack = stack_geometry([square, square, square], [1, 2, 3], layers)
    @test [level.bottom for level in CalvanaPlots._drawn_levels(stack, 0, 1)] ≈ [0.0, 1.1, 2.3]
end

@testset "group centres are weighted by area" begin
    regions = [
        AARegion(AARect(0, 0, 1, 1)),
        AARegion(AARect(2, 0, 6, 2)),
        AARegion(AARect(10, 0, 11, 1)),
    ]
    stack = stack_geometry(regions, [1, 1, 1], PLACEMENT_LAYERS[1:1])
    # Group 1 is the unit square (area 1, centre 0.5) and the 4 x 2 block (area 8, centre 4).
    centre = (1 * 0.5 + 8 * 4.0) / 9
    shifts = CalvanaPlots._group_shifts(stack, [1, 1, 2], 1.0, 2)
    @test first(shifts[1]) ≈ centre - 10.5
end

@testset "groups longer than the Tiles are refused" begin
    stack = stack_geometry([AARegion(AARect(0, 0, 1, 1))], [1], PLACEMENT_LAYERS[1:1])
    @test_throws DimensionMismatch CalvanaPlots._group_shifts(stack, [1, 2], 1.0, nothing)
end

@testset "faces meet within the tolerance of the thickest Layer, not of a unit" begin
    square = AARegion(AARect(0, 0, 1, 1))
    near = [
        (name=:A, bottom=0.0, thickness=1e-3, fixed=false),
        (name=:B, bottom=1e-3 + 1e-12, thickness=1e-3, fixed=false),
    ]
    far = [
        (name=:A, bottom=0.0, thickness=1e-3, fixed=false),
        (name=:B, bottom=1e-3 + 1e-9, thickness=1e-3, fixed=false),
    ]
    rests = CalvanaPlots._drawn_levels(stack_geometry([square, square], [1, 2], near), 0, 1)
    apart = CalvanaPlots._drawn_levels(stack_geometry([square, square], [1, 2], far), 0, 1)
    @test rests[2].bottom ≈ 1e-3 + 1.0
    @test apart[2].bottom ≈ 1e-3 + 1e-9
end
