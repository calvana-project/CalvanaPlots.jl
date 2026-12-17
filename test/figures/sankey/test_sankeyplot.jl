# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

"""
    children(plot, type)

Return the plot's children of `type`, in drawing order.
"""
children(plot, type) = [child for child in plot.plots if child isa type]

"""
    texts(plot)

Return every text the plot writes, in drawing order.
"""
function texts(plot)
    return reduce(
        vcat, [string.(child.text[]) for child in children(plot, Makie.Text)]; init=String[]
    )
end

const FLOW_FROM = ["VDD", "VDD", "/CORE", "/CORE", "/MC"]
const FLOW_TO = ["/CORE", "/MC", "sink", "board", "board"]
const FLOW_WATTS = [3.0, 2.5, 2.5, 0.5, 2.0]

function draw(; kwargs...)
    return sankeyplot(
        FLOW_FROM, FLOW_TO, FLOW_WATTS; quantity=CalvanaPlots.POWER, kwargs...
    )
end

@testset "a Sankey diagram: a bar per name, a ribbon per link" begin
    figure, axis, plot = draw()
    @test plot.names[] == ["VDD", "/CORE", "/MC", "sink", "board"]
    @test plot.columns[] == [0, 1, 1, 2, 2]
    @test length(children(plot, Makie.Band)) == 5
    @test length(children(plot, Makie.Poly)) == 5
    @testset "names with their totals, both sides where they differ" begin
        @test texts(plot) == [
            "VDD  5.5 W",
            "/CORE  3 W",
            "/MC  in 2.5 W, out 2 W",
            "sink  2.5 W",
            "board  2.5 W",
        ]
    end
    @testset "an unbalanced bar is two half-bars, each as long as its side" begin
        mc = children(plot, Makie.Poly)[3][1][]
        @test length(mc) == 2  # two rectangles
        @test mc[1].widths[2] ≈ 2.5 && mc[2].widths[2] ≈ 2.0
        @test only(children(plot, Makie.Poly)[2][1][]).widths[2] ≈ 3.0
    end
    @testset "a difference within rounding is no difference" begin
        (; plot) = sankeyplot(["A", "B"], ["B", "C"], [1.5, 1.5 - 1e-12])
        @test length(children(plot, Makie.Poly)[2][1][]) == 1
        @test texts(plot)[2] == "B  1.5"
        @testset "the plots' tolerance: within √eps balanced, past it not" begin
            within = sankeyplot(["A", "B"], ["B", "C"], [1.0, 1.0 + 1e-8]).plot
            @test length(children(within, Makie.Poly)[2][1][]) == 1
            past = sankeyplot(["A", "B"], ["B", "C"], [1.0, 1.0 + 1e-7]).plot
            @test texts(past)[2] == "B  in 1, out 1.0000001"
        end
    end
    @testset "in and out written with as many digits as tell them apart" begin
        (; plot) = sankeyplot(["A", "B"], ["B", "C"], [100.0, 100.4])
        @test texts(plot)[2] == "B  in 100, out 100.4"
    end
end

@testset "the first column's bars in the group colours, the rest grey" begin
    (; plot) = sankeyplot(["A", "B", "C"], ["C", "C", "D"], [1.0, 1.0, 2.0])
    @test plot.names[] == ["A", "C", "B", "D"]  # as they first appear, either end
    palette = CalvanaPlots._group_colors()
    style = CalvanaPlots._STYLE.sankeyplot
    bars = children(plot, Makie.Poly)  # one per name, in the order of `names`
    # A and B, the first column, in the group colours in turn; C and D grey.
    @test bars[1].color[] == palette[1] && bars[3].color[] == palette[2]
    @test bars[2].color[] == bars[4].color[] == Makie.to_color(style.bar_color)
    ribbons = children(plot, Makie.Band)
    first_ribbon = ribbons[1].color[]
    @test first_ribbon.r == palette[1].r && first_ribbon.alpha ≈ style.ribbon_alpha
    later = Makie.to_color(style.ribbon_color)
    @test ribbons[3].color[] == Makie.RGBAf(later.r, later.g, later.b, style.ribbon_alpha)
end

@testset "where the bars, half-bars, ribbons and names are drawn" begin
    (; plot) = draw()
    half = CalvanaPlots._STYLE.sankeyplot.bar_width / 2
    layout = CalvanaPlots._sankey_layout(FLOW_FROM, FLOW_TO, FLOW_WATTS)
    core = only(children(plot, Makie.Poly)[2][1][])
    @test core.origin ≈ [1 - half, layout.tops[2] - 3.0] && core.widths ≈ [2half, 3.0]
    left, right = children(plot, Makie.Poly)[3][1][]  # /MC, 2.5 in and 2 out
    @test left.origin ≈ [1 - half, layout.tops[3] - 2.5]
    @test right.origin ≈ [1, layout.tops[3] - 2.0] && right.widths ≈ [half, 2.0]
    ribbon = children(plot, Makie.Band)[1]  # VDD to /CORE, 3 W
    upper, lower = ribbon[1][], ribbon[2][]
    @test first(upper) ≈ Makie.Point2f(half, layout.tops[1])
    @test last(upper)[1] ≈ 1 - half
    @test all(k -> upper[k][2] - lower[k][2] ≈ 3.0, eachindex(upper))
    names = children(plot, Makie.Text)
    @test names[1].align[] == (:right, :center) && names[2].align[] == (:left, :center)
end

@testset "a link that crosses a column goes through it at the column's middle" begin
    (; plot) = sankeyplot(["A", "B", "A"], ["B", "C", "C"], [1.0, 1.0, 2.0])
    @test length(children(plot, Makie.Poly)) == 3  # no bar for the pass
    @test length(children(plot, Makie.Band)) == 4  # A to C in two stretches
    xs = [first(band[1][])[1] for band in children(plot, Makie.Band)]
    @test count(x -> x ≈ 1, xs) == 1  # one stretch leaves the pass from its middle
    @test plot.columns[] == [0, 1, 2]
end

@testset "the order of a column, chosen by the caller" begin
    from, to = ["A", "B", "N", "M"], ["M", "N", "P", "Q"]
    given = sankeyplot(from, to, ones(4)).plot
    fewer = sankeyplot(from, to, ones(4); order=:fewer_crossings).plot
    bottoms(plot) = [first(p[1][]).origin[2] for p in children(plot, Makie.Poly)]
    @test bottoms(given) != bottoms(fewer)
end

@testset "the axis made wide again when the figure is resized" begin
    figure, axis, plot = draw()
    before = axis.finallimits[].widths[1]
    Makie.resize!(figure, 300, 400)
    Makie.update_state_before_display!(figure)
    @test axis.finallimits[].widths[1] > before  # narrower in pixels: more span for names
end

@testset "hovering names a ribbon's link and weight, and a bar's flows" begin
    (; plot) = draw()
    @test children(plot, Makie.Band)[1].inspector_label[](nothing, 1, nothing) ==
        "VDD → /CORE: 3 W"
    @test children(plot, Makie.Poly)[3].inspector_label[](nothing, 1, nothing) ==
        "/MC\nin 2.5 W\nout 2 W"
    @testset "a bar's name written short, a ribbon's hover long" begin
        (; plot) = sankeyplot(["a"], ["b"], [0.08612]; quantity=CalvanaPlots.POWER)
        @test "b  86 mW" in texts(plot)
        ribbon = only(children(plot, Makie.Band))
        @test ribbon.inspector_label[](nothing, 1, nothing) == "a → b: 86.12 mW"
    end
end

@testset "the axis made wide enough for the names, and drawn into a cell" begin
    figure, axis, plot = draw()
    shown = axis.finallimits[]
    low, high = shown.origin[1], shown.origin[1] + shown.widths[1]
    # Bars span -0.03 to 2.03; the names reach further on either side.
    @test low < -0.1 && high > 2.1
    @test !axis.xgridvisible[] && !axis.leftspinevisible[]
    figure = Makie.Figure()
    ax, drawn = sankeyplot(figure[1, 2], FLOW_FROM, FLOW_TO, FLOW_WATTS)
    @test ax isa Makie.Axis && drawn.names[] == plot.names[]
    own = Makie.Axis(figure[2, 1])
    @test sankeyplot!(own, FLOW_FROM, FLOW_TO, FLOW_WATTS) isa CalvanaPlots.SankeyPlot
end

@testset "names of mixed kinds are drawn, each written as a string" begin
    (; plot) = sankeyplot([:A, 2], [2, "C"], [1.0, 1.0])
    @test plot.names[] == ["A", "2", "C"]
end

@testset "a quantity that does not add up is refused" begin
    @test_throws "does not add up" sankeyplot(
        ["A"], ["B"], [1.0]; quantity=CalvanaPlots.TEMPERATURE
    )
    @test_throws "expected a Quantity" sankeyplot(["A"], ["B"], [1.0]; quantity=:power)
end
