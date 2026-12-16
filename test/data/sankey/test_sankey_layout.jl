# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# Power from a domain to two blocks, and on to where the heat leaves; /MC takes 2.5 W and
# passes on 2 W.
const SANKEY_FROM = ["VDD", "VDD", "/CORE", "/CORE", "/MC"]
const SANKEY_TO = ["/CORE", "/MC", "sink", "board", "board"]
const SANKEY_WEIGHTS = [3.0, 2.5, 2.5, 0.5, 2.0]

function layout(; kwargs...)
    return CalvanaPlots._sankey_layout(
        SANKEY_FROM, SANKEY_TO, SANKEY_WEIGHTS; gap=0.1, kwargs...
    )
end

@testset "a name's column: one right of the furthest name flowing into it" begin
    (; names, columns) = layout()
    @test names == ["VDD", "/CORE", "/MC", "sink", "board"]  # as they first appear
    @test columns == [0, 1, 1, 2, 2]
    @testset "a link that skips a column" begin
        skip = CalvanaPlots._sankey_layout(
            ["A", "A", "B"], ["B", "C", "C"], [1.0, 1.0, 1.0]
        )
        @test skip.columns == [0, 1, 2]  # C is right of B, which A feeds
    end
end

@testset "what flows in and out of each name" begin
    (; inflow, outflow) = layout()
    @test inflow == [0.0, 3.0, 2.5, 2.5, 2.5]
    @test outflow == [5.5, 3.0, 2.0, 0.0, 0.0]
end

@testset "each column's bars stacked top first, centred on 0, a gap apart" begin
    (; tops) = layout()
    longest = 5.5  # VDD's column, and /CORE's and /MC's: 3 and 2.5 long
    gap = 0.1 * longest
    @test tops[1] ≈ 5.5 / 2
    @test tops[2] ≈ (3.0 + 2.5 + gap) / 2
    @test tops[3] ≈ tops[2] - 3.0 - gap  # /MC's slot is its larger side, 2.5
    @test tops[4] ≈ (2.5 + 2.5 + gap) / 2
end

@testset "a bar's ribbons stacked in the order of where they go, top first" begin
    (; links, tops) = layout()
    # /CORE sends to sink, the higher bar, from its top, and to board below it.
    to_sink = only(l for l in links if l.source == 2 && l.target == 4)
    to_board = only(l for l in links if l.source == 2 && l.target == 5)
    @test to_sink.from ≈ tops[2] && to_board.from ≈ tops[2] - 2.5
    # board takes /CORE's, from the higher bar, on top of /MC's.
    from_mc = only(l for l in links if l.source == 3)
    @test to_board.to ≈ tops[5] && from_mc.to ≈ tops[5] - 0.5
    @testset "not in the order the links are given" begin
        swapped = CalvanaPlots._sankey_layout(
            ["A", "A"], ["Y", "X"], [1.0, 1.0]; order=:given
        )
        # Y is above X; A's ribbon to Y leaves from A's top.
        y, x = swapped.links
        @test y.from ≈ swapped.tops[1] && x.from ≈ swapped.tops[1] - 1
    end
end

@testset "a link of weight zero or not finite is not drawn" begin
    (; names, links) = CalvanaPlots._sankey_layout(
        ["A", "A", "A", "A"], ["B", "C", "D", "E"], [1.0, 0.0, NaN, Inf]
    )
    @test names == ["A", "B"] && length(links) == 1
end

@testset "the order of a column: as given, or with fewer crossings" begin
    # A feeds Y and B feeds X: given, X and Y are in the order they appear and cross.
    from, to = ["A", "B"], ["Y", "X"]
    given = CalvanaPlots._sankey_layout(from, to, [1.0, 1.0])
    @test given.tops[2] > given.tops[4]  # Y above X
    fewer = CalvanaPlots._sankey_layout(from, to, [1.0, 1.0]; order=:fewer_crossings)
    names = fewer.names
    a, b = findfirst(==("A"), names), findfirst(==("B"), names)
    x, y = findfirst(==("X"), names), findfirst(==("Y"), names)
    # Each target level with its source: A above B, so Y above X, nothing crossing.
    @test (fewer.tops[a] > fewer.tops[b]) == (fewer.tops[y] > fewer.tops[x])
end

@testset "what a Sankey diagram cannot draw is refused" begin
    @test_throws "go round in a cycle" CalvanaPlots._sankey_layout(
        ["A", "B", "C"], ["B", "C", "A"], [1.0, 1.0, 1.0]
    )
    @test_throws "go round in a cycle" CalvanaPlots._sankey_layout(["A"], ["A"], [1.0])
    @test_throws "is -1.0; a flow is never negative" CalvanaPlots._sankey_layout(
        ["A"], ["B"], [-1.0]
    )
    @test_throws "order is :sorted" CalvanaPlots._sankey_layout(
        ["A"], ["B"], [1.0]; order=:sorted
    )
    @test_throws DimensionMismatch CalvanaPlots._sankey_layout(["A"], ["B", "C"], [1.0])
    @test_throws DimensionMismatch CalvanaPlots._sankey_layout(["A"], ["B"], [1.0, 2.0])
end
