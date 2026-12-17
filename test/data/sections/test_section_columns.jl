# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

include("sections_setup.jl")

using CalvanaEngine.Catalog: tiles
using CalvanaEngine.Vocabulary: VoltageDomain
using CalvanaPlots: _column_region, _column_values, _hottest_tile, _section_profiles

# BOARD, DIE, SINK, AMBIENT
const COLUMN_STACK = stack_geometry(SECTION_CHIP.chip, SECTION_CHIP.catalog)

"""
    layered_values(per_layer)

Return one value per Tile of the section chip, each Tile taking its Layer's entry of
`per_layer`, a function of the Tile's rectangle's west edge.
"""
function layered_values(per_layer)
    values = fill(NaN, maximum(maximum(g.tiles) for g in COLUMN_STACK))
    for (code, geometry) in enumerate(COLUMN_STACK)
        for (rect, tile) in zip(geometry.rects, geometry.tiles)
            values[tile] = per_layer[code](rect.west)
        end
    end
    return values
end

# The board at 300 K; CORE_0, x from 0 to 5, at 360 K and CORE_1, x from 5 to 20, at
# 340 K; the sink's west Tiles, x below 10, at 310 K and its east Tiles at 320 K; the air at
# 318.15 K.
const COLUMN_VALUES = layered_values([
    west -> 300.0,
    west -> west < 5 ? 360.0 : 340.0,
    west -> west < 10 ? 310.0 : 320.0,
    west -> 318.15,
])

@testset "a column is its region projected, each Tile weighted by the area it shares" begin
    region = _column_region(COLUMN_STACK, tiles(SECTION_CHIP.catalog, "/S0/CORE_1"))
    values = _column_values(COLUMN_STACK, COLUMN_VALUES, region)
    # CORE_1 spans x 5 to 20: 5 of it over the sink's west Tiles, 10 over its east Tiles.
    @test values[3] ≈ (5 * 310 + 10 * 320) / 15
    @test values[2] ≈ 340.0
    @test values[1] ≈ 300.0
end

@testset "a column's width does not follow how a Layer above it is cut" begin
    region = _column_region(COLUMN_STACK, tiles(SECTION_CHIP.catalog, "/S0/CORE_0"))
    # CORE_0 lies under the sink's west Tiles alone: the east Tiles, which touch the
    # west Tiles but not the block, take no part.
    @test _column_values(COLUMN_STACK, COLUMN_VALUES, region)[3] ≈ 310.0
end

@testset "a Tile the column misses takes no part, an infinite value neither" begin
    values = copy(COLUMN_VALUES)
    east = [
        tile for
        (rect, tile) in zip(COLUMN_STACK[3].rects, COLUMN_STACK[3].tiles) if rect.west >= 10
    ]
    values[east] .= Inf
    region = _column_region(COLUMN_STACK, tiles(SECTION_CHIP.catalog, "/S0/CORE_0"))
    @test _column_values(COLUMN_STACK, values, region)[3] ≈ 310.0  # was NaN, from 0 * Inf
end

@testset "a Tile whose value is not finite takes no part in a Layer's mean" begin
    values = copy(COLUMN_VALUES)
    values[only(tiles(SECTION_CHIP.catalog, "/S0/CORE_0"))] = Inf
    # The mean was infinite, from the one Tile.
    @test _column_values(COLUMN_STACK, values, nothing)[2] ≈ 340.0
    # It was CORE_0's, the infinite one; now a Tile of CORE_1, at 340 K, the hottest left.
    @test _hottest_tile(COLUMN_STACK, values) in tiles(SECTION_CHIP.catalog, "/S0/CORE_1")
end

@testset "the average column weights each Tile by its area" begin
    values = _column_values(COLUMN_STACK, COLUMN_VALUES, nothing)
    @test values[2] ≈ (5 * 360 + 15 * 340) / 20
end

@testset "a Tile with no value is left out, and a Layer with none left has none" begin
    values = copy(COLUMN_VALUES)
    values[only(tiles(SECTION_CHIP.catalog, "/S0/CORE_0"))] = NaN
    average = _column_values(COLUMN_STACK, values, nothing)
    @test average[2] ≈ 340.0
    region = _column_region(COLUMN_STACK, tiles(SECTION_CHIP.catalog, "/S0/CORE_0"))
    @test isnan(_column_values(COLUMN_STACK, values, region)[2])
end

@testset "the hottest Tile is found off the held Layers" begin
    values = copy(COLUMN_VALUES)
    values[last(COLUMN_STACK).tiles] .= 1000.0  # the air, held, is not a candidate
    @test _hottest_tile(COLUMN_STACK, values) ==
        only(tiles(SECTION_CHIP.catalog, "/S0/CORE_0"))
    tied = copy(COLUMN_VALUES)
    sink = COLUMN_STACK[3].tiles
    tied[sink] .= 2000.0
    @test _hottest_tile(COLUMN_STACK, tied) == first(sink)  # of a tie, the first
    @test_throws "none is the hottest" _hottest_tile(
        COLUMN_STACK, fill(NaN, length(values))
    )
end

@testset "section profiles: one per column, named, in order" begin
    core = only(tiles(SECTION_CHIP.catalog, "/S0/CORE_0"))
    profiles = _section_profiles(
        COLUMN_STACK,
        COLUMN_VALUES,
        [:average, :hottest, "/S0/CORE_1", core],
        SECTION_CHIP.catalog,
    )
    @test first.(profiles) == [
        "average",
        "hottest, /S0/CORE_0 on DIE (Tile $core)",
        "/S0/CORE_1",
        "/S0/CORE_0 on DIE (Tile $core)",
    ]
    @test last(profiles[2]) ≈ last(profiles[4])
    @test first(only(_section_profiles(COLUMN_STACK, COLUMN_VALUES, :average, nothing))) ==
        "average"
end

@testset "section profiles refuse an empty, unknown or unfound column" begin
    catalog = SECTION_CHIP.catalog
    @test_throws "columns is empty" _section_profiles(
        COLUMN_STACK, COLUMN_VALUES, Any[], catalog
    )
    @test_throws "column is :coolest" _section_profiles(
        COLUMN_STACK, COLUMN_VALUES, :coolest, catalog
    )
    @test_throws "names no Tile" _section_profiles(
        COLUMN_STACK, COLUMN_VALUES, VoltageDomain(:SPARE), catalog
    )
    @test_throws "Tile 99 is not on this chip" _section_profiles(
        COLUMN_STACK, COLUMN_VALUES, 99, catalog
    )
    @test_throws "needs the chip's catalog" _section_profiles(
        COLUMN_STACK, COLUMN_VALUES, "/S0/CORE_0", nothing
    )
end
