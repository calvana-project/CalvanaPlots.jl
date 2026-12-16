# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

include(joinpath(@__DIR__, "..", "..", "links_fixture.jl"))

@testset "a grid of links: sources across, targets down, each link once" begin
    grid = CalvanaPlots._link_grid(
        [:COMPUTE, "IO", "COMPUTE", "COMPUTE"],
        ["/CORE_1", "/CORE_1", "/CORE_0", "/CORE_1"],
        nothing,
        nothing,
    )
    @test grid.columns == ["COMPUTE", "IO"]  # as they first appear, written as strings
    @test grid.rows == ["/CORE_1", "/CORE_0"]
    @test grid.links == [(1, 1), (2, 1), (1, 2)]  # by row, then column; the repeat once
    @testset "names given keep their order and show what has no link" begin
        given = CalvanaPlots._link_grid(
            ["IO"], ["/L2"], ["COMPUTE", "IO", "COMPUTE"], ["/GPU", "/L2"]
        )
        @test given.columns == ["COMPUTE", "IO"]
        @test given.rows == ["/GPU", "/L2"]
        @test given.links == [(2, 2)]
    end
    @testset "a name the names given leave out is added after them, with a warning" begin
        grid = @test_logs (:warn, r"\"NPU\"") CalvanaPlots._link_grid(
            ["IO", "IO"], ["/L2", "NPU"], nothing, ["/L2"]
        )
        @test grid.rows == ["/L2", "NPU"]
        @test grid.links == [(1, 1), (1, 2)]
    end
    @testset "no link at all" begin
        empty = CalvanaPlots._link_grid(String[], String[], ["A"], nothing)
        @test empty.columns == ["A"] && isempty(empty.rows) && isempty(empty.links)
    end
    @test_throws DimensionMismatch CalvanaPlots._link_grid(
        ["A"], String[], nothing, nothing
    )
end

@testset "a chip's links, from each Activity to what runs it" begin
    (; chip, catalog) = links_chip()
    links = CalvanaPlots._chip_links(chip, catalog, nothing)
    @test links.source_names == ["ACCEL", "COMPUTE", "IO", "MEMORY"]  # as the vocabulary codes them
    @test links.target_names == ["/CORE_0", "/CORE_1", "/L2", "/GPU"]  # the tree's order
    @test collect(zip(links.sources, links.targets)) == [
        ("COMPUTE", "/CORE_0"),
        ("COMPUTE", "/CORE_1"),
        ("IO", "/CORE_1"),
        ("IO", "/L2"),
        ("MEMORY", "/L2"),
    ]
    @testset "a selection's groups, each linked to what any of its Tiles runs" begin
        vdd_io = CalvanaEngine.Vocabulary.VoltageDomain(:VDD_IO)
        grouped = CalvanaPlots._chip_links(chip, catalog, ["/CORE_1", vdd_io])
        @test grouped.target_names == ["/CORE_1", "VDD_IO"]
        @test collect(zip(grouped.sources, grouped.targets)) == [
            ("COMPUTE", "/CORE_1"),
            ("IO", "/CORE_1"),
            ("IO", "VDD_IO"),
            ("MEMORY", "VDD_IO"),
        ]
    end
    @testset "a selection the chip cannot read is refused" begin
        @test_throws "names no node" CalvanaPlots._chip_links(chip, catalog, "/CPU")
        @test_throws "Tile 99 is not on this chip" CalvanaPlots._chip_links(
            chip, catalog, [99]
        )
        @test_throws "the selection is empty" CalvanaPlots._chip_links(chip, catalog, [])
    end
end
