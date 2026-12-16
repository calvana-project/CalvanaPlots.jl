# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

include(joinpath(@__DIR__, "..", "..", "links_fixture.jl"))

"""
    children(plot, type)

Return the plot's children of `type`, in drawing order.
"""
children(plot, type) = [child for child in plot.plots if child isa type]

"""
    tick_names(ticks)

Return the text of each of an axis's tick labels, rich text read as its plain string.
"""
function tick_names(ticks)
    return [
        String(label isa Makie.RichText ? join(_texts(label)) : label) for label in ticks[2]
    ]
end
function _texts(label::Makie.RichText)
    return reduce(vcat, [_texts(child) for child in label.children]; init=String[])
end
_texts(text::AbstractString) = [text]

"""
    tick_colors(ticks)

Return the colour of each of an axis's tick labels, `nothing` for one with no colour of its
own.
"""
function tick_colors(ticks)
    return [get(label.attributes, :color, nothing) for label in ticks[2]]
end

const LINK_SOURCES = ["COMPUTE", "COMPUTE", "MEMORY"]
const LINK_TARGETS = ["/CORE_0", "/CORE_1", "/L2"]

function draw(; kwargs...)
    return linkplot(
        LINK_SOURCES,
        LINK_TARGETS;
        source_names=["COMPUTE", "MEMORY", "IO"],
        target_names=["/CORE_0", "/CORE_1", "/L2", "/GPU"],
        kwargs...,
    )
end

@testset "a matrix of links: a column per source, a row per target, a dot per link" begin
    figure, axis, plot = draw()
    @test plot.columns[] == ["COMPUTE", "MEMORY", "IO"]
    @test plot.rows[] == ["/CORE_0", "/CORE_1", "/L2", "/GPU"]
    @test plot.links[] == [(1, 1), (1, 2), (2, 3)]
    dots = only(children(plot, Makie.Scatter))
    # The first row at the top: row r of 4 is drawn at 4 - r + 1.
    @test dots[1][] == Makie.Point2f[(1, 4), (1, 3), (2, 2)]
    palette = CalvanaPlots._group_colors()
    @test dots.color[] == [palette[1], palette[1], palette[2]]
    @test dots.inspector_label[](nothing, 3, nothing) == "MEMORY → /L2"
    @testset "the rows and the columns named on the axis" begin
        @test tick_names(axis.xticks[]) == ["COMPUTE", "MEMORY", "IO\n(no link)"]
        @test tick_names(axis.yticks[]) == ["/CORE_0", "/CORE_1", "/L2", "/GPU  (no link)"]
        @test axis.yticks[][1] == [4, 3, 2, 1]
        error = Makie.to_color(CalvanaPlots._STYLE.error_color)
        @test tick_colors(axis.xticks[]) == [palette[1], palette[2], error]
        @test tick_colors(axis.yticks[])[end] == error
        @test all(isnothing, tick_colors(axis.yticks[])[1:3])
    end
end

@testset "each row a line in two greys in turn, each column in its colour" begin
    (; plot) = draw()
    solid, dashed = children(plot, Makie.LineSegments)
    style = CalvanaPlots._STYLE
    greys = Makie.to_color.(collect(style.linkplot.row_colors))
    palette = CalvanaPlots._group_colors()
    # Rows 1, 2, 3 have links, then columns 1 and 2; two points each.
    @test solid.color[] ==
        repeat([greys[1], greys[2], greys[1], palette[1], palette[2]]; inner=2)
    @test solid.linestyle[] == Makie.convert_attribute(:solid, Makie.key"linestyle"())
    @testset "a row or a column with no link: dashed, in the colour of an error" begin
        error = Makie.to_color(style.error_color)
        # Makie turns a named line style into its pattern; compare the patterns.
        @test dashed.linestyle[] ==
            Makie.convert_attribute(style.error_linestyle, Makie.key"linestyle"())
        @test all(==(error), dashed.color[])
        # The fourth row, across, and the third column, down.
        @test dashed[1][] == Makie.Point2f[(0.5, 1), (3.5, 1), (3, 0.5), (3, 4.5)]
    end
end

@testset "a chip's matrix: its Activities across, its Leaves down" begin
    (; chip, catalog) = links_chip()
    figure, axis, plot = linkplot(chip, catalog)
    @test plot.columns[] == ["ACCEL", "COMPUTE", "IO", "MEMORY"]
    @test plot.rows[] == ["/CORE_0", "/CORE_1", "/L2", "/GPU"]
    @test plot.links[] == [(2, 1), (2, 2), (3, 2), (3, 3), (4, 3)]
    @test tick_names(axis.xticks[])[1] == "ACCEL\n(no link)"  # in its place, first
    @test tick_names(axis.yticks[])[end] == "/GPU  (no link)"
    @testset "the words beside an empty row or column, the caller's" begin
        (; axis) = linkplot(chip, catalog; empty_row="no input", empty_column="no block")
        @test tick_names(axis.xticks[])[1] == "ACCEL\n(no block)"
        @test tick_names(axis.yticks[])[end] == "/GPU  (no input)"
    end
    @testset "rows by a selection" begin
        (; plot) = linkplot(chip, catalog, ["/CORE_1", "/GPU"])
        @test plot.rows[] == ["/CORE_1", "/GPU"]
        @test plot.links[] == [(2, 1), (3, 1)]
    end
end

@testset "drawn into a cell of a figure, or into an axis of the caller's" begin
    figure = Makie.Figure()
    axis, plot = linkplot(figure[1, 2], LINK_SOURCES, LINK_TARGETS)
    @test axis isa Makie.Axis && plot.links[] == [(1, 1), (1, 2), (2, 3)]
    @test axis.xaxisposition[] === :top
    own = Makie.Axis(figure[2, 1])
    drawn = linkplot!(own, LINK_SOURCES, LINK_TARGETS)
    @test tick_names(own.yticks[]) == ["/CORE_0", "/CORE_1", "/L2"]
    @test drawn.rows[] == ["/CORE_0", "/CORE_1", "/L2"]
end

@testset "no link at all draws the empty rows and columns only" begin
    (; plot) = linkplot(String[], String[]; source_names=["A"], target_names=["B"])
    @test isempty(children(plot, Makie.Scatter))
    @test length(children(plot, Makie.LineSegments)) == 1
end

@testset "targets with not one per source are refused" begin
    @test_throws DimensionMismatch linkplot(["A", "B"], ["C"])
    @test_throws DimensionMismatch linkplot(["A"], ["B", "C"])
end

@testset "a name the names given leave out is drawn after them, marked not listed" begin
    figure, axis, plot = @test_logs (:warn, r"\"/NPU\"") match_mode = :any linkplot(
        ["COMPUTE", "COMPUTE", "DMA"],
        ["/CORE_0", "/NPU", "/CORE_0"];
        source_names=["COMPUTE"],
        target_names=["/CORE_0", "/GPU"],
    )
    @test plot.rows[] == ["/CORE_0", "/GPU", "/NPU"] && plot.unlisted_rows[] == [3]
    @test plot.unlisted_columns[] == [2]
    @test tick_names(axis.yticks[]) == ["/CORE_0", "/GPU  (no link)", "/NPU  (not listed)"]
    @test tick_names(axis.xticks[]) == ["COMPUTE", "DMA\n(not listed)"]
    hint = Makie.to_color(CalvanaPlots._STYLE.hint_color)
    note = last(axis.yticks[][2]).children[2]
    @test note.attributes[:color] == hint
end

@testset "names of mixed kinds are drawn, each written as a string" begin
    (; plot) = linkplot([:A, 2], [1, :B])
    @test plot.columns[] == ["A", "2"] && plot.rows[] == ["1", "B"]
    typed = CalvanaEngine.Vocabulary.ActivityName(:COMPUTE)
    @test linkplot([typed], ["/CORE"]).plot.columns[] == ["COMPUTE"]
end

@testset "an empty row or column in the middle keeps the colours of its place" begin
    figure, axis, plot = linkplot(
        ["COMPUTE", "MEMORY"],
        ["/CORE_0", "/L2"];
        source_names=["COMPUTE", "IO", "MEMORY"],
        target_names=["/CORE_0", "/GPU", "/L2"],
    )
    solid = first(children(plot, Makie.LineSegments))
    greys = Makie.to_color.(collect(CalvanaPlots._STYLE.linkplot.row_colors))
    palette = CalvanaPlots._group_colors()
    # Rows 1 and 3, then columns 1 and 3: each the colour of its place, the second skipped.
    @test solid.color[] == repeat([greys[1], greys[1], palette[1], palette[3]]; inner=2)
    @test only(children(plot, Makie.Scatter)).color[] == [palette[1], palette[3]]
    @test tick_colors(axis.xticks[])[3] == palette[3]
end

@testset "what the figure promises of its axis, lines, dots and style" begin
    figure, axis, plot = draw(; markersize=20)
    @test !axis.xgridvisible[] && !axis.ygridvisible[]
    @test !axis.leftspinevisible[] && !axis.topspinevisible[]
    @test !axis.xticksvisible[] && !axis.yticksvisible[]
    @test all(==(20), only(children(plot, Makie.Scatter)).markersize[])
    @test all(line -> !line.inspectable[], children(plot, Makie.LineSegments))
    @testset "the caller's axis and figure attributes win" begin
        given = draw(; axis=(; xaxisposition=:bottom), figure=(; size=(300, 200)))
        @test given.axis.xaxisposition[] === :bottom
        @test given.figure.scene.viewport[].widths == [300, 200]
    end
    @testset "the error's mark: apart from every group colour, and dashed" begin
        style = CalvanaPlots._STYLE
        error = Makie.to_color(style.error_color)
        @test all(color -> Makie.to_color(color) != error, style.group_colors.first)
        solid, dashed = children(plot, Makie.LineSegments)
        @test dashed.linestyle[] != solid.linestyle[]
    end
end
