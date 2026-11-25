# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using CalvanaEngine.Geometry: AARect, AARegion

const COUPLED_LAYERS = [
    (name=:DIE, bottom=0.0, thickness=0.5, fixed=false),
    (name=:SINK, bottom=0.5, thickness=2.0, fixed=false),
]
# Two die Tiles under one sink Tile: the sink shares half of its area with each.
const COUPLED_STACK = stack_geometry(
    [
        AARegion(AARect(0, 0, 2, 2)),
        AARegion(AARect(2, 0, 4, 2)),
        AARegion(AARect(1, 0, 4, 2)),
    ],
    [1, 1, 2],
    COUPLED_LAYERS,
)

@testset "where coupling lines are anchored" begin
    anchors = CalvanaPlots._coupling_anchors(COUPLED_STACK, [(1, 3), (2, 3)])
    @testset "at the centre of the area two Tiles share" begin
        @test (anchors[1].x, anchors[1].y) == (1.5, 1.0)
        @test (anchors[2].x, anchors[2].y) == (3.0, 1.0)
        @test (anchors[1].lower_layer, anchors[1].upper_layer) == (1, 2)
    end
    @testset "a pair sharing no area gets no line" begin
        apart = stack_geometry(
            [AARegion(AARect(0, 0, 1, 1)), AARegion(AARect(5, 5, 6, 6))],
            [1, 2],
            COUPLED_LAYERS,
        )
        @test isempty(CalvanaPlots._coupling_anchors(apart, [(1, 2)]))
    end
    @testset "refuses a Tile the stack does not hold" begin
        @test_throws "coupling (1, 9) names a Tile" CalvanaPlots._coupling_anchors(
            COUPLED_STACK, [(1, 9)]
        )
    end
end

@testset "where coupling lines are drawn" begin
    anchors = CalvanaPlots._coupling_anchors(COUPLED_STACK, [(1, 3), (2, 3)])
    levels = CalvanaPlots._drawn_levels(COUPLED_STACK, 0, 1.0)  # exploded by 1
    no_shift = fill((0.0, 0.0), 3)
    lines(drawn, selection; levels=levels) =
        CalvanaPlots._coupling_lines(anchors, levels, no_shift, drawn, selection)

    @testset "from the lower Tile's top face to the upper Tile's bottom face" begin
        (; ends) = lines([true, true], Int[])
        @test ends[1] == ((1.5, 1.0, 0.5), (1.5, 1.0, 1.5))
    end
    @testset "upside down, from the lower Tile's bottom to the upper Tile's top" begin
        flipped = [(; bottom=(-(l.bottom + l.thickness)), l.thickness) for l in levels]
        (; ends) = lines([true, true], Int[]; levels=flipped)
        @test ends[1] == ((1.5, 1.0, -0.5), (1.5, 1.0, -1.5))
    end
    @testset "only between Layers drawn" begin
        @test isempty(lines([true, false], Int[]).ends)
    end
    @testset "a line touching a selected Tile is marked" begin
        @test lines([true, true], [2]).selected == [false, true]
    end
end

@testset "coupling refusals and weights, both sides" begin
    @testset "a missing lower Tile is refused as a missing upper one is" begin
        @test_throws "coupling (9, 1) names a Tile" CalvanaPlots._coupling_anchors(
            COUPLED_STACK, [(9, 1)]
        )
    end
    @testset "the anchor is weighted by the area shared" begin
        # A lower Tile of two rectangles, 1 x 2 and 3 x 2, under one upper Tile over both.
        lower = AARegion([AARect(0, 0, 1, 2), AARect(1, 0, 4, 2)])
        stack = stack_geometry(
            [lower, AARegion(AARect(0, 0, 4, 2))], [1, 2], COUPLED_LAYERS
        )
        anchor = only(CalvanaPlots._coupling_anchors(stack, [(1, 2)]))
        @test anchor.x ≈ (2 * 0.5 + 6 * 2.5) / 8
    end
    @testset "a line touching a selected upper Tile is marked" begin
        anchors = CalvanaPlots._coupling_anchors(COUPLED_STACK, [(1, 3), (2, 3)])
        levels = CalvanaPlots._drawn_levels(COUPLED_STACK, 0, 0)
        (; selected) = CalvanaPlots._coupling_lines(
            anchors, levels, fill((0.0, 0.0), 3), [true, true], [3]
        )
        @test selected == [true, true]
    end
end
