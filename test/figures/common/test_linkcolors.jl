# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using CalvanaPlots: POWER, TEMPERATURE, MARGIN, _link_cell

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

"""
    unlinked(name, how, others=true) -> String

Return the warning `linkcolors!` gives for a plot of the function `name` that colours as
`how` says, left unlinked, the others given linked where `others` is set.
"""
function unlinked(name, how, others=true)
    return "linkcolors!: this $name $how: it has no range to share, and is left " *
           "unlinked" *
           (others ? "; the others are linked" : "")
end

@testset "a plot of categories is left unlinked with a warning, and the others linked" begin
    # It was refused beside a quantity, as plain numbers, though it holds no values.
    a, b = map_of([1.0, 2.0]; quantity=POWER), map_of([3.0, 6.0]; quantity=POWER)
    named = map_of([:x, :y])
    by_categories = "colours by categories, not by values"
    @test_logs (:warn, unlinked("tilemap", by_categories)) linkcolors!(a, named, b)
    @test a.tile_colorrange[] == b.tile_colorrange[] == (1.0, 6.0)
    @test length(_link_cell(named).group) == 1
    @test named.linked_span[] === nothing
    @testset "a plot in one colour, and a 3D view of categories, alike" begin
        one = map_of(:red)
        view3d = stackplot3d(LINK_STACK; color=[:x, :y]).plot
        @test_logs (
            :warn, unlinked("tilemap", "is drawn in one colour, not coloured by values")
        ) (:warn, unlinked("stackplot3d", by_categories)) linkcolors!(one, a, view3d)
        @test length(_link_cell(one).group) == length(_link_cell(view3d).group) == 1
    end
    @testset "with no plot left to link, the warning says nothing of others" begin
        @test_logs (:warn, unlinked("tilemap", by_categories, false)) linkcolors!(named)
    end
end

@testset "lanes with no value behind them are left unlinked, with a warning" begin
    # They were linked, adding no values, where a map of categories was refused.
    a = map_of([1.0, 2.0]; quantity=POWER)
    lanes = laneplot(["core0"], [0.0], [2.0], ["fft"]; quantity=POWER)
    by_categories = "colours by categories, not by values"
    @test_logs (:warn, unlinked("laneplot", by_categories)) linkcolors!(a, lanes.plot)
    @test a.tile_colorrange[] == (1.0, 2.0)
    @test length(_link_cell(lanes.plot).group) == 1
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
    @testset "plain numbers beside a quantity" begin
        @test_throws "plain numbers and Power in W" linkcolors!(
            map_of([1.0, 2.0]), map_of([1.0, 2.0]; quantity=POWER)
        )
    end
end

"""
    refused(name) -> String

Return the message `linkcolors!` refuses a plot of the function `name` with.
"""
function refused(name)
    return "this $name keeps no link group: linkcolors! links CalvanaPlots figures that " *
           "colour by values through a colour range"
end

@testset "a plot keeping no link group is refused, by ArgumentError" begin
    # It was a MethodError: only three figures, listed by type, were linked.
    @test_throws ArgumentError(refused("timeplot")) linkcolors!(
        map_of([1.0, 2.0]), timeplot([0.0, 1.0], [1.0, 2.0]).plot
    )
    @test_throws ArgumentError(refused("lines")) linkcolors!(
        Makie.lines([0.0, 1.0], [1.0, 2.0]).plot
    )
    @testset "Makie's own heatmap, though it colours by value" begin
        heatmap = Makie.heatmap([1.0 2.0; 3.0 4.0]).plot
        @test_throws ArgumentError(refused("heatmap")) linkcolors!(
            map_of([1.0, 2.0]), heatmap
        )
    end
end

@testset "a call refused links nothing and warns of nothing" begin
    a, b = map_of([1.0, 2.0]; quantity=POWER), map_of([3.0, 6.0]; quantity=TEMPERATURE)
    named = map_of([:x, :y])
    @test_logs min_level = Base.CoreLogging.Warn @test_throws ArgumentError linkcolors!(
        a, named, b
    )
    @test length(_link_cell(a).group) == length(_link_cell(b).group) == 1
    @test_logs min_level = Base.CoreLogging.Warn @test_throws ArgumentError linkcolors!(
        named, a, Makie.lines([0.0, 1.0], [1.0, 2.0]).plot
    )
end

@testset "a plot given a link group lacking what linkcolors! reads is a bug" begin
    lines = Makie.lines([0.0, 1.0], [1.0, 2.0]).plot
    message =
        "a plot keeping a link group keeps value_span, linked_span, quantity and units; " *
        "this lines keeps no value_span, linked_span, quantity or units"
    @test_throws AssertionError(message) CalvanaPlots._keep_link_group!(lines, :values)
end

# A recipe of no figure of the package's that keeps a link group, as the package's
# colouring figures do.
Makie.@recipe SpanKeeper (values,) begin
    quantity = nothing
    units = :plot
    linked_span = nothing
end
function Makie.plot!(plot::SpanKeeper)
    map!(CalvanaPlots._value_span, plot.attributes, [:values], :value_span)
    CalvanaPlots._keep_link_group!(plot, :values)
    return plot
end

# A recipe drawing a plot that keeps a link group inside itself.
Makie.@recipe Wrapper (values,) begin end
function Makie.plot!(plot::Wrapper)
    spankeeper!(plot, plot.values)
    return plot
end

@testset "a plot given a link group by its recipe is linked, whatever the recipe" begin
    axis = Makie.Axis(Makie.Figure()[1, 1])
    kept = Makie.plot!(
        axis, SpanKeeper(([5.0, 40.0],), Dict{Symbol,Any}(:quantity => POWER))
    )
    a = map_of([1.0, 2.0]; quantity=POWER)
    linkcolors!(a, kept)
    @test a.tile_colorrange[] == (1.0, 40.0)
    @test kept.linked_span[] == (1.0, 40.0)
end

@testset "linking is transitive: a with b, then b with c, gives the three one range" begin
    a, b, c = map_of([1.0, 2.0]), map_of([10.0, 20.0]), map_of([100.0, 200.0])
    linkcolors!(a, b)
    linkcolors!(b, c)
    # The first link was lost to the second: a kept (1, 20), b and c (10, 200).
    @test a.tile_colorrange[] == b.tile_colorrange[] == c.tile_colorrange[] == (1.0, 200.0)
    c.color = [100.0, 300.0]
    @test a.tile_colorrange[] == (1.0, 300.0)
    @testset "linking a plot of one group with one of another joins both groups" begin
        d, e = map_of([0.5, 1.0]), map_of([2.0, 3.0])
        linkcolors!(d, e)
        linkcolors!(e, a)
        @test d.tile_colorrange[] == c.tile_colorrange[] == (0.5, 300.0)
        e.color = [2.0, 400.0]
        @test b.tile_colorrange[] == (0.5, 400.0)
    end
end

@testset "a plot deleted from its figure adds no values to its group" begin
    a, b = map_of([1.0, 2.0]), map_of([10.0, 20.0])
    figure, axis, c = tilemap(LINK_STACK, :DIE; color=[100.0, 200.0])
    linkcolors!(a, b, c)
    @test a.tile_colorrange[] == (1.0, 200.0)
    delete!(axis, c)
    a.color = [1.0, 3.0]
    @test a.tile_colorrange[] == b.tile_colorrange[] == (1.0, 20.0)
end

"""
    linked_and_dropped(a) -> WeakRef

Link `a` with a map made here, drop that map's figure, and return a weak reference to the
map, to see whether anything of `a`'s keeps it.
"""
@noinline function linked_and_dropped(a)
    dropped = map_of([5.0, 6.0])
    linkcolors!(a, dropped)
    return WeakRef(dropped)
end

@testset "a plot linked and then dropped is let go by the plots linked with it" begin
    # Every plot's listener held every plot it was linked with.
    a = map_of([1.0, 2.0])
    dropped = linked_and_dropped(a)
    Makie.current_figure!(nothing)
    GC.gc(true)
    @test dropped.value === nothing
end

@testset "what a figure returns is linked as its plot" begin
    a = tilemap(LINK_STACK, :DIE; color=[1.0, 2.0])
    b = tilemap(Makie.Figure()[1, 1], LINK_STACK, :DIE; color=[3.0, 6.0])
    @test a isa Makie.FigureAxisPlot && b isa Makie.AxisPlot
    linkcolors!(a, b)
    @test a.plot.tile_colorrange[] == b.plot.tile_colorrange[] == (1.0, 6.0)
end

@testset "each plot is listened to once, whatever the number of links" begin
    a, b = map_of([1.0, 2.0]), map_of([3.0, 4.0])
    before = length(a.deregister_callbacks)
    linkcolors!(a, b)
    linkcolors!(a, b)
    linkcolors!(b, a)
    @test length(a.deregister_callbacks) == before + 1
    @test length(b.deregister_callbacks) == before + 1
end

@testset "a group holds each plot once, however often it is linked" begin
    a, b, c = map_of([1.0, 2.0]), map_of([3.0, 4.0]), map_of([5.0, 6.0])
    linkcolors!(a, b)
    linkcolors!(a, b)
    linkcolors!(b, c)
    @test length(_link_cell(a).group) == 3
end

@testset "a plot linked with none is given no span" begin
    a = map_of([1.0, 2.0])
    linkcolors!(a)
    @test a.linked_span[] === nothing
end

@testset "a plot whose parent plot is deleted is no longer drawn" begin
    axis = Makie.Axis(Makie.Figure()[1, 1])
    wrapper = wrapper!(axis, [5.0, 40.0])
    inner = only(wrapper.plots)
    a = map_of([1.0, 2.0])
    linkcolors!(a, inner)
    @test a.tile_colorrange[] == (1.0, 40.0)
    delete!(axis, wrapper)
    a.color = [1.0, 3.0]
    @test a.tile_colorrange[] == (1.0, 3.0)
end

@testset "a deleted member keeps its range when the others change" begin
    a, b = map_of([1.0, 2.0]), map_of([10.0, 20.0])
    figure, axis, c = tilemap(LINK_STACK, :DIE; color=[100.0, 200.0])
    linkcolors!(a, b, c)
    delete!(axis, c)
    a.color = [1.0, 3.0]
    @test c.tile_colorrange[] == (1.0, 200.0)
end

@testset "plots all deleted are linked to no effect, not a BoundsError" begin
    _, axis_a, a = tilemap(LINK_STACK, :DIE; color=[1.0, 2.0])
    _, axis_b, b = tilemap(LINK_STACK, :DIE; color=[1.0, 2.0])
    delete!(axis_a, a)
    delete!(axis_b, b)
    @test linkcolors!(a, b) === nothing
    @test linkcolors!(a) === nothing
    @test a.linked_span[] === b.linked_span[] === nothing
end
