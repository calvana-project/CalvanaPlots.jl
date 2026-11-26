# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using CalvanaEngine.Geometry: AARect

@testset "the parts of a span left uncovered" begin
    @test CalvanaPlots._uncovered((0.0, 4.0), NTuple{2,Float64}[]) == [(0.0, 4.0)]
    @test CalvanaPlots._uncovered((0.0, 4.0), [(1.0, 2.0)]) == [(0.0, 1.0), (2.0, 4.0)]
    @test CalvanaPlots._uncovered((0.0, 4.0), [(2.0, 4.0), (0.0, 1.0)]) == [(1.0, 2.0)]
    @test isempty(CalvanaPlots._uncovered((0.0, 4.0), [(0.0, 3.0), (2.0, 4.0)]))
end

@testset "outlines" begin
    # An L shape as a column and the piece east of it, and a square apart.
    rects = [AARect(0, 0, 1, 2), AARect(1, 0, 2, 1), AARect(3, 0, 5, 2)]

    @testset "a shape of several rectangles is outlined as one" begin
        outline = CalvanaPlots._outline(rects, [1, 1, 2], 0)
        ends, from = outline.ends, outline.rects
        @test length(ends) == 7 + 4
        @test ((1.0, 0.0), (1.0, 1.0)) ∉ ends  # the side the two rectangles share
        @test ((1.0, 1.0), (1.0, 2.0)) in ends  # the part of it that is outline
        @test count(==(3), from) == 4
    end
    @testset "rectangles of different owners are outlined apart" begin
        @test length(CalvanaPlots._outline(rects, [1, 2, 3], 0).ends) == 12
    end
    @testset "a rectangle with no owner gets no outline" begin
        @test length(CalvanaPlots._outline(rects, [1, 1, 0], 0).ends) == 7
    end
    @testset "an offset draws the outline inside the shape, its corners meeting" begin
        (; ends) = CalvanaPlots._outline(rects[3:3], [1], 0.25)
        @test ((3.25, 0.25), (3.25, 1.75)) in ends  # west, shortened at both convex corners
        @test ((3.25, 1.75), (4.75, 1.75)) in ends  # north
    end
    @testset "an offset outline of an L shape turns at its concave corner" begin
        (; ends) = CalvanaPlots._outline(rects[1:2], [1, 1], 0.1)
        corners = Set(point for piece in ends for point in piece)
        # The inner L: every corner is the end of two pieces, and nothing overshoots.
        @test corners == Set([
            (0.1, 0.1),
            (1.0, 0.1),
            (1.9, 0.1),
            (1.9, 0.9),
            (0.9, 0.9),
            (0.9, 1.9),
            (0.1, 1.9),
        ])
    end
end

@testset "two rectangles meeting at a corner are outlined apart" begin
    corner = [AARect(0, 0, 1, 1), AARect(1, 1, 2, 2)]
    @test length(CalvanaPlots._outline(corner, [1, 1], 0).ends) == 8
end

@testset "a covered stretch inside another leaves nothing" begin
    @test isempty(CalvanaPlots._uncovered((0.0, 4.0), [(0.0, 4.0), (1.0, 2.0)]))
end
