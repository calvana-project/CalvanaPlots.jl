# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using Makie: Makie

"""
    viewport(block) -> Makie.Rect2

Return the area `block` takes in its figure once the figure is laid out.
"""
function viewport(block)
    return if block isa Makie.Axis
        block.scene.viewport[]
    else
        block.layoutobservables.computedbbox[]
    end
end

"""
    laid_out(figure) -> figure

Lay `figure` out, as showing it does, and return it.
"""
function laid_out(figure)
    Makie.update_state_before_display!(figure)
    return figure
end

@testset "a figure dropped is freed with its key" begin
    draw() = (timeplot([1.0, 2.0], [1.0 2.0; 3.0 4.0]); nothing)
    draw()
    GC.gc(true)
    before = length(CalvanaPlots._KEYS)
    foreach(_ -> draw(), 1:5)
    GC.gc(true)
    GC.gc(true)
    @test length(CalvanaPlots._KEYS) <= before
end

@testset "a key replaced leaves one legend, and none once cleared" begin
    figure, axis, plot = timeplot([1.0, 2.0], [1.0 2.0])
    timeplot!(axis, [1.0, 2.0], [3.0 4.0])
    @test count(block -> block isa Makie.Legend, figure.content) == 1
    CalvanaPlots._set_key!(axis)
    @test count(block -> block isa Makie.Legend, figure.content) == 0
    @test CalvanaPlots._legend_of(axis) === nothing
    @test isempty(CalvanaPlots._key_of(axis))
end

@testset "a key replaced stops the listeners that fitted it" begin
    figure, axis, plot = timeplot([1.0, 2.0], rand(12, 2); legend=true)
    listening() = length(axis.scene.viewport.listeners)
    before = listening()
    foreach(_ -> timeplot!(axis, [1.0, 2.0], rand(12, 2); legend=true), 1:3)
    @test listening() == before
end

@testset "axes stacked in a column keep one width, whatever their keys hold" begin
    figure = Makie.Figure()
    top, _ = timeplot(figure[1, 1], [1.0, 2.0], [1.0 2.0]; names=["a"])
    middle, _ = timeplot(
        figure[2, 1], [1.0, 2.0], [1.0 2.0; 3.0 4.0]; names=["a much longer name", "b"]
    )
    bottom, _ = laneplot(figure[3, 1], ["core0"], [1.0], [2.0], ["fft"])
    laid_out(figure)
    @test viewport(top).widths[1] ==
        viewport(middle).widths[1] ==
        viewport(bottom).widths[1]
    @test viewport(top).origin[1] ==
        viewport(middle).origin[1] ==
        viewport(bottom).origin[1]
end

@testset "a figure drawn in a cell keeps its key within the cell" begin
    figure = Makie.Figure()
    axis, _ = timeplot(figure[1, 1], [1.0, 2.0], [1.0 2.0]; names=["a"])
    neighbour = Makie.Axis(figure[1, 2])
    laid_out(figure)
    legend = CalvanaPlots._legend_of(axis)
    right_edge = viewport(legend).origin[1] + viewport(legend).widths[1]
    @test right_edge <= viewport(neighbour).origin[1]
end

@testset "the key stands off the labels of a second value axis" begin
    figure, axis, _ = timeplot(
        [1.0, 2.0], [300.0 310.0]; quantity=CalvanaPlots.TEMPERATURE, names=["die"]
    )
    timeplot!(axis, [1.0, 2.0], [5.0 6.0]; quantity=CalvanaPlots.POWER, names=["power"])
    laid_out(figure)
    right = only(filter(ax -> ax !== axis, CalvanaPlots._axes_in_cell(axis)))
    labels_end =
        viewport(right).origin[1] +
        viewport(right).widths[1] +
        right.layoutobservables.protrusions[].right
    @test viewport(CalvanaPlots._legend_of(axis)).origin[1] >= labels_end
end

@testset "a legend past the style's limit stands below the axis, across" begin
    count = CalvanaPlots._STYLE.legend_max_entries + 2
    figure, axis, _ = timeplot([1.0, 2.0], rand(count, 2); legend=true)
    laid_out(figure)
    legend = CalvanaPlots._legend_of(axis)
    @test legend.orientation[] == :horizontal
    legend_top = viewport(legend).origin[2] + viewport(legend).widths[2]
    @test legend_top <= viewport(axis).origin[2]
    @testset "its entries wrap into more rows when the figure narrows" begin
        wide = legend.nbanks[]
        Makie.resize!(figure, 300, 600)
        laid_out(figure)
        @test legend.nbanks[] > wide
    end
end

@testset "a colour bar and a legend stand side by side, the bar first" begin
    figure = Makie.Figure()
    axis = Makie.Axis(figure[1, 1])
    elements = [Makie.PolyElement(; color=:red)]
    CalvanaPlots._set_key!(
        axis;
        colorbar=(; colormap=:viridis, limits=(0, 1), label="x"),
        legend=(; elements, labels=["a"]),
    )
    laid_out(figure)
    bar = CalvanaPlots._key_piece(axis, Makie.Colorbar)
    legend = CalvanaPlots._legend_of(axis)
    @test viewport(bar).origin[1] < viewport(legend).origin[1]
    @test viewport(bar).origin[1] >= viewport(axis).origin[1] + viewport(axis).widths[1]
end

@testset "a legend is shown by its keyword, or while it has few entries" begin
    limit = CalvanaPlots._STYLE.legend_max_entries
    @test CalvanaPlots._shows_legend(nothing, limit)
    @test !CalvanaPlots._shows_legend(nothing, limit + 1)
    @test CalvanaPlots._shows_legend(true, limit + 1)
    @test !CalvanaPlots._shows_legend(false, 1)
    @test_throws ArgumentError CalvanaPlots._shows_legend(:yes, 1)
end
