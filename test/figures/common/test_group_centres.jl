# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using CalvanaEngine.Geometry: AARect, AARegion

const CENTRE_LAYER = [(name=:DIE, bottom=0.0, thickness=0.1, fixed=false)]

@testset "a group's centre is its rectangles' centre, weighted by area" begin
    regions = [
        AARegion(AARect(0, 0, 1, 1)),
        AARegion(AARect(2, 0, 6, 2)),
        AARegion(AARect(10, 0, 11, 1)),
    ]
    stack = stack_geometry(regions, [1, 1, 1], CENTRE_LAYER)
    centres = CalvanaPlots._group_centres(stack, [1, 1, 2])
    # Group 1 is the unit square (area 1, centre 0.5) and the 4 x 2 block (area 8, centre 4).
    @test first(centres.groups[1]) ≈ (1 * 0.5 + 8 * 4.0) / 9
    @test centres.groups[2] == (10.5, 0.5)
    @test !haskey(centres.groups, 0)
end

@testset "group numbers not one per Tile are refused" begin
    stack = stack_geometry([AARegion(AARect(0, 0, 1, 1))], [1], CENTRE_LAYER)
    @test_throws DimensionMismatch CalvanaPlots._group_centres(stack, [1, 2])
end

@testset "the chip's centre counts only the Layers drawn" begin
    stack = stack_geometry(
        [AARegion(AARect(0, 0, 1, 1)), AARegion(AARect(0, 0, 10, 10))],
        [1, 2],
        [
            (name=:DIE, bottom=0.0, thickness=0.1, fixed=false),
            (name=:SINK, bottom=0.1, thickness=5.0, fixed=false),
        ],
    )
    @test CalvanaPlots._group_centres(stack, [1, 0]; drawn=[true, false]).chip == (0.5, 0.5)
    both = CalvanaPlots._group_centres(stack, [1, 0]).chip
    @test both[1] ≈ (1 * 0.5 + 100 * 5.0) / 101
end
