# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# Power from a domain to two blocks, and on to where the heat leaves; /MC takes 2.5 W and
# passes on 2 W.
const SANKEY_FROM = ["VDD", "VDD", "/CORE", "/CORE", "/MC"]
const SANKEY_TO = ["/CORE", "/MC", "sink", "board", "board"]
const SANKEY_WEIGHTS = [3.0, 2.5, 2.5, 0.5, 2.0]

function layout(; kwargs...)
    return CalvanaPlots._sankey_layout(SANKEY_FROM, SANKEY_TO, SANKEY_WEIGHTS; kwargs...)
end

"""
    stretch(layout, source, target)

Return the ribbon of `layout` from the name `source` to the name `target`.
"""
function stretch(layout, source, target)
    number(name) = findfirst(==(name), layout.names)
    return only(
        r for
        r in layout.ribbons if r.source == number(source) && r.target == number(target)
    )
end

@testset "a name's column: one right of the furthest name flowing into it" begin
    (; names, columns) = layout()
    @test names == ["VDD", "/CORE", "/MC", "sink", "board"]  # as they first appear
    @test columns == [0, 1, 1, 2, 2]
    @testset "the furthest, whichever comes first" begin
        # D is fed from B, in column 1, and from C, in column 2: D is in column 3.
        late = CalvanaPlots._sankey_layout(
            ["A", "A", "C", "B"], ["B", "C", "D", "D"], ones(4)
        )
        early = CalvanaPlots._sankey_layout(
            ["A", "A", "B", "C"], ["B", "C", "D", "D"], ones(4)
        )
        @test late.columns[1:4] == [0, 1, 1, 2] && early.columns[1:4] == [0, 1, 1, 2]
        chain = CalvanaPlots._sankey_layout(["A", "B", "A"], ["B", "C", "C"], ones(3))
        @test chain.columns[1:3] == [0, 1, 2]
    end
    @testset "a name with nothing flowing out stays in its column" begin
        # C takes from A and sends nothing on: column 1, beside B, not the last.
        sink = CalvanaPlots._sankey_layout(["A", "A", "B"], ["B", "C", "D"], ones(3))
        @test sink.names == ["A", "B", "C", "D"] && sink.columns[1:4] == [0, 1, 1, 2]
    end
end

@testset "what flows in and out of each name" begin
    (; inflow, outflow) = layout()
    @test inflow == [0.0, 3.0, 2.5, 2.5, 2.5]
    @test outflow == [5.5, 3.0, 2.0, 0.0, 0.0]
end

@testset "each column stacked top first, centred on 0, one gap in every column" begin
    (; tops) = layout(; gaps=0.5)
    # The longest column is 5.5, VDD's; the most crowded holds two slots, so its one gap
    # takes half the longest column.
    gap = 0.5 * 5.5
    @test tops[1] ≈ 5.5 / 2
    @test tops[2] ≈ (3.0 + 2.5 + gap) / 2
    @test tops[3] ≈ tops[2] - 3.0 - gap  # /MC's slot is its larger side, 2.5
    @test tops[4] ≈ (2.5 + 2.5 + gap) / 2
    @testset "the gaps of the most crowded column take the share given" begin
        many = CalvanaPlots._sankey_layout(fill("A", 5), ["B", "C", "D", "E", "F"], ones(5))
        spacing = many.tops[2] - many.tops[3] - 1  # between two bars of length 1
        @test 4 * spacing ≈ 0.5 * 5  # four gaps, half of the longest column, 5
    end
end

@testset "a slot's ribbons stacked in the order of the middle at their other end" begin
    l = layout()
    # /CORE sends to sink, the higher bar, from its top, and to board below it.
    @test stretch(l, "/CORE", "sink").from ≈ l.tops[2]
    @test stretch(l, "/CORE", "board").from ≈ l.tops[2] - 2.5
    # board takes /CORE's, from the higher bar, on top of /MC's.
    @test stretch(l, "/CORE", "board").to ≈ l.tops[5]
    @test stretch(l, "/MC", "board").to ≈ l.tops[5] - 0.5
    @testset "not in the order the links are given" begin
        swapped = CalvanaPlots._sankey_layout(["A", "A"], ["Y", "X"], [1.0, 1.0])
        @test stretch(swapped, "A", "Y").from ≈ swapped.tops[1]
        @test stretch(swapped, "A", "X").from ≈ swapped.tops[1] - 1
    end
    @testset "by the other end's middle, not its top" begin
        # P is a long bar whose top is above Q's but whose middle is below Q's.
        tall = CalvanaPlots._sankey_layout(
            ["A", "A", "Z", "Z"], ["P", "Q", "Q", "R"], [1.0, 1.0, 0.1, 8.0]
        )
        p, q = findfirst(==("P"), tall.names), findfirst(==("Q"), tall.names)
        middle(n) = tall.tops[n] - max(tall.inflow[n], tall.outflow[n]) / 2
        higher = middle(p) > middle(q) ? "P" : "Q"
        @test stretch(tall, "A", higher).from ≈ tall.tops[1]
    end
end

@testset "a link that crosses a column goes through a gap kept for it" begin
    # A to C skips column 1, where B is: a pass in column 1 carries it.
    routed = CalvanaPlots._sankey_layout(["A", "B", "A"], ["B", "C", "C"], [1.0, 1.0, 2.0])
    @test routed.names == ["A", "B", "C"]
    @test length(routed.columns) == 4 && routed.columns[4] == 1  # the pass
    @test routed.inflow[4] == routed.outflow[4] == 2.0
    # The link is two stretches, each told the names it leaves and reaches.
    through = [r for r in routed.ribbons if r.origin == 1 && r.ending == 3]
    @test [(r.source, r.target) for r in through] == [(1, 4), (4, 3)]
    @test all(r -> r.weight == 2.0, through)
    # The pass and B do not overlap.
    b, pass = routed.tops[2], routed.tops[4]
    @test b - 1 >= pass || pass - 2 >= b
end

@testset "a link of weight zero is not drawn" begin
    (; names, ribbons) = CalvanaPlots._sankey_layout(["A", "A"], ["B", "C"], [1.0, 0.0])
    @test names == ["A", "B"] && length(ribbons) == 1
end

@testset "the order of a column: as given, or with fewer crossings" begin
    # A feeds M and B feeds N, and N feeds P and M feeds Q: given, P comes before Q and
    # the ribbons into column 2 cross.
    from, to = ["A", "B", "N", "M"], ["M", "N", "P", "Q"]
    crossing(l) =
        (l.tops[l.names .== "M"][1] - l.tops[l.names .== "N"][1]) *
        (l.tops[l.names .== "Q"][1] - l.tops[l.names .== "P"][1]) < 0
    @test crossing(CalvanaPlots._sankey_layout(from, to, ones(4)))
    @test !crossing(CalvanaPlots._sankey_layout(from, to, ones(4); order=:fewer_crossings))
    @testset "the heavier link pulls harder" begin
        # C is linked to X by 9 and to Y by 1; D to X by 1 and Y by 9: C ends beside X.
        weighted = CalvanaPlots._sankey_layout(
            ["X", "X", "Y", "Y"],
            ["D", "C", "C", "D"],
            [1.0, 9.0, 1.0, 9.0];
            order=:fewer_crossings,
        )
        top(n) = weighted.tops[findfirst(==(n), weighted.names)]
        @test (top("C") > top("D")) == (top("X") > top("Y"))
    end
end

@testset "what a Sankey diagram cannot draw is refused" begin
    @test_throws "go round in a cycle" CalvanaPlots._sankey_layout(
        ["A", "B", "C"], ["B", "C", "A"], [1.0, 1.0, 1.0]
    )
    @test_throws "go round in a cycle" CalvanaPlots._sankey_layout(["A"], ["A"], [1.0])
    @testset "the cycle's names alone, not those after it" begin
        message = try
            CalvanaPlots._sankey_layout(["A", "B", "B"], ["B", "A", "C"], ones(3))
        catch error
            error.msg
        end
        @test occursin("\"A\", \"B\";", message) && !occursin("\"C\"", message)
    end
    @testset "a weight that is negative or not finite" begin
        for weight in (-1.0, NaN, Inf, -Inf)
            @test_throws "is $weight; a flow is a finite number" CalvanaPlots._sankey_layout(
                ["A"], ["B"], [weight]
            )
        end
    end
    @test_throws "order is :sorted" CalvanaPlots._sankey_layout(
        ["A"], ["B"], [1.0]; order=:sorted
    )
    @test_throws DimensionMismatch CalvanaPlots._sankey_layout(["A"], ["B", "C"], [1.0])
    @test_throws DimensionMismatch CalvanaPlots._sankey_layout(["A"], ["B"], [1.0, 2.0])
end

@testset "two numbers written apart where they differ" begin
    @test CalvanaPlots._distinct_numbers(100.0, 100.4) == ("100", "100.4")
    @test CalvanaPlots._distinct_numbers(2.5, 2.0) == ("2.5", "2")
    @test CalvanaPlots._distinct_numbers(3.0, 3.0) == ("3", "3")
end
