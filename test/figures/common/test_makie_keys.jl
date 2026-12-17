# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using Makie: Makie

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

@testset "a key replaced leaves no listener behind, collected or not" begin
    figure, axis, plot = timeplot([1.0, 2.0], rand(12, 2); legend=true)
    GC.gc(true)
    viewport_listeners() = length(axis.scene.viewport.listeners)
    label_listeners() = length(axis.layoutobservables.protrusions.listeners)
    before = (viewport_listeners(), label_listeners())
    for _ in 1:3
        timeplot!(axis, [1.0, 2.0], rand(12, 2); legend=true)
        GC.gc(true)
    end
    @test (viewport_listeners(), label_listeners()) == before
end

@testset "a key replaced leaves no empty layout in the cell" begin
    figure, axis, plot = timeplot([1.0, 2.0], [1.0 2.0]; names=["a"])
    layouts() = count(block -> block isa Makie.GridLayout, Makie.contents(figure.layout))
    before = layouts()
    foreach(_ -> timeplot!(axis, [1.0, 2.0], [1.0 2.0]; names=["b"]), 1:3)
    @test layouts() == before
end

@testset "axes stacked in a column keep one width, whatever their keys hold" begin
    figure = Makie.Figure()
    top, _ = timeplot(figure[1, 1], [1.0, 2.0], [1.0 2.0]; names=["a"])
    middle, _ = timeplot(
        figure[2, 1], [1.0, 2.0], [1.0 2.0; 3.0 4.0]; names=["a much longer name", "b"]
    )
    bottom, _ = laneplot(figure[3, 1], ["core0"], [1.0], [2.0], ["fft"])
    laid_out(figure)
    @test drawn_area(top).widths[1] ==
        drawn_area(middle).widths[1] ==
        drawn_area(bottom).widths[1]
    @test drawn_area(top).origin[1] ==
        drawn_area(middle).origin[1] ==
        drawn_area(bottom).origin[1]
end

@testset "a figure drawn in a cell keeps its key within the cell" begin
    figure = Makie.Figure()
    axis, _ = timeplot(figure[1, 1], [1.0, 2.0], [1.0 2.0]; names=["a"])
    neighbour = Makie.Axis(figure[1, 2])
    laid_out(figure)
    legend = CalvanaPlots._legend_of(axis)
    right_edge = drawn_area(legend).origin[1] + drawn_area(legend).widths[1]
    @test right_edge <= drawn_area(neighbour).origin[1]
end

@testset "the key stands off the labels of a second value axis" begin
    figure, axis, _ = timeplot(
        [1.0, 2.0], [300.0 310.0]; quantity=CalvanaPlots.TEMPERATURE, names=["die"]
    )
    timeplot!(axis, [1.0, 2.0], [5.0 6.0]; quantity=CalvanaPlots.POWER, names=["power"])
    laid_out(figure)
    right = only(filter(ax -> ax !== axis, CalvanaPlots._axes_in_cell(axis)))
    labels_end =
        drawn_area(right).origin[1] +
        drawn_area(right).widths[1] +
        right.layoutobservables.protrusions[].right
    @test drawn_area(CalvanaPlots._legend_of(axis)).origin[1] >= labels_end
end

@testset "a legend past the style's limit stands below the axis, across" begin
    count = CalvanaPlots._STYLE.legend_max_entries + 2
    figure, axis, _ = timeplot([1.0, 2.0], rand(count, 2); legend=true)
    laid_out(figure)
    legend = CalvanaPlots._legend_of(axis)
    @test legend.orientation[] == :horizontal
    legend_top = drawn_area(legend).origin[2] + drawn_area(legend).widths[2]
    labels_bottom = drawn_area(axis).origin[2] - axis.layoutobservables.protrusions[].bottom
    @test legend_top <= labels_bottom
    @test drawn_area(legend).widths[1] <= drawn_area(axis).widths[1]
    @testset "at exactly the limit, it stands beside the axis" begin
        limit = CalvanaPlots._STYLE.legend_max_entries
        beside = timeplot([1.0, 2.0], rand(limit, 2); legend=true).axis
        @test CalvanaPlots._legend_of(beside).orientation[] == :vertical
    end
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
    @test drawn_area(bar).origin[1] < drawn_area(legend).origin[1]
    @test drawn_area(bar).origin[1] >=
        drawn_area(axis).origin[1] + drawn_area(axis).widths[1]
end

@testset "a legend is shown by its keyword, or while it has few entries" begin
    limit = CalvanaPlots._STYLE.legend_max_entries
    @test CalvanaPlots._shows_legend(nothing, limit)
    @test !CalvanaPlots._shows_legend(nothing, limit + 1)
    @test CalvanaPlots._shows_legend(true, limit + 1)
    @test !CalvanaPlots._shows_legend(false, 1)
    @test_throws ArgumentError CalvanaPlots._shows_legend(:yes, 1)
end

@testset "a key beside the axis is centred on it" begin
    figure = Makie.Figure(; size=(600, 900))
    axis, _ = timeplot(figure[1, 1], [1.0, 2.0], [1.0 2.0]; names=["a"])
    laid_out(figure)
    centre(area) = area.origin[2] + area.widths[2] / 2
    @test abs(
        centre(drawn_area(CalvanaPlots._legend_of(axis))) - centre(drawn_area(axis))
    ) <= 1
end

@testset "a legend across wraps into as many rows as the width needs" begin
    figure = Makie.Figure()
    legend = Makie.Legend(
        figure[1, 1],
        [Makie.LineElement(; color=:red) for _ in 1:14],
        fill("abcdefghij", 14);
        patchsize=(20, 20),
        patchlabelgap=5,
        labelsize=10,
        colgap=16,
    )
    # An entry is 20 + 5 + 0.6 × 10 × 10 = 85 pixels wide, with a gap of 16: within 500,
    # (500 + 16) / (85 + 16) = 5.1, so five fit across, and 14 entries take three rows.
    @test CalvanaPlots._legend_rows(legend, 500) == 3
    @test CalvanaPlots._legend_rows(legend, 2000) == 1
    @test CalvanaPlots._legend_rows(legend, 50) == 14
end

@testset "figures sharing an axis share one key, gathered from them all" begin
    figure, axis, _ = laneplot(
        ["core0"],
        [0.0],
        [2.0],
        ["fft"];
        background=([0.0, 1.0, 2.0], [40.0 60.0]),
        quantity=CalvanaPlots.TEMPERATURE,
    )
    timeplot!(axis, [0.0, 2.0], [1.0 2.0]; names=["power"])
    labels = [entry.label[] for entry in CalvanaPlots._legend_of(axis).entrygroups[][1][2]]
    @test labels == ["fft", "power"]
    @test CalvanaPlots._key_piece(axis, Makie.Colorbar) !== nothing
    @testset "a figure whose legend is off adds no entry, and takes none away" begin
        timeplot!(axis, [0.0, 2.0], [3.0 4.0]; names=["hidden"], legend=false)
        @test [
            entry.label[] for entry in CalvanaPlots._legend_of(axis).entrygroups[][1][2]
        ] == ["fft", "power"]
        @test CalvanaPlots._key_piece(axis, Makie.Colorbar) !== nothing
    end
end
