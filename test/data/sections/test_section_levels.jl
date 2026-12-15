# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

include("sections_setup.jl")

using CalvanaPlots:
    _chip_interfaces,
    _difference_unit,
    _interface_heights,
    _section_levels,
    _section_xrange,
    _short_number

# BOARD, DIE, SINK, AMBIENT
const LEVEL_STACK = stack_geometry(SECTION_CHIP.chip, SECTION_CHIP.catalog)

@testset "section levels: equal heights draw every band as high as the next" begin
    (; bands) = _section_levels(LEVEL_STACK, :equal)
    heights = [band.top - band.bottom for band in bands[1:3]]
    @test all(≈(first(heights)), heights)
    @test bands[1].top ≈ bands[2].bottom
    @test bands[2].top ≈ bands[3].bottom
end

@testset "section levels: true heights draw each band as thick as it is" begin
    (; bands) = _section_levels(LEVEL_STACK, :thickness)
    @test [band.top - band.bottom for band in bands[1:3]] ≈ [2.0, 0.15, 6.9]
end

@testset "section levels: a held Layer takes no height and is drawn beyond the stack" begin
    (; bands, held, low, high) = _section_levels(LEVEL_STACK, :equal)
    @test isnan(bands[4].bottom) && isnan(bands[4].top)
    @test all(isnan, held[1:3])
    @test held[4] > bands[3].top
    @test low < bands[1].bottom && high > held[4]
end

@testset "section levels: no room for a held line is left at an end with none" begin
    (; bands, held, low, high) = _section_levels(LEVEL_STACK, :equal)
    span = bands[3].top - bands[1].bottom
    @test bands[1].bottom - low < 0.05 * span  # nothing held below the board
    @test high - held[4] < 0.05 * span
end

@testset "section levels: a held Layer below the stack is drawn below it" begin
    stack = stack_geometry(
        [AARegion(AARect(0, 0, 1, 1)), AARegion(AARect(0, 0, 1, 1))],
        [1, 2],
        [
            (name=:CASE_AIR, bottom=-1.0, thickness=1.0, fixed=true),
            (name=:DIE, bottom=0.0, thickness=0.5, fixed=false),
        ],
    )
    (; bands, held, low) = _section_levels(stack, :equal)
    @test held[1] < bands[2].bottom
    @test low < held[1]
end

@testset "section levels: two Layers side by side share one band height" begin
    stack = stack_geometry(
        [
            AARegion(AARect(0, 0, 2, 1)),
            AARegion(AARect(0, 0, 1, 1)),
            AARegion(AARect(1, 0, 2, 1)),
        ],
        [1, 2, 3],
        [
            (name=:BASE, bottom=0.0, thickness=0.5, fixed=false),
            (name=:LEFT, bottom=0.5, thickness=0.2, fixed=false),
            (name=:RIGHT, bottom=0.5, thickness=0.2, fixed=false),
        ],
    )
    (; bands) = _section_levels(stack, :thickness)
    @test bands[2] == bands[3]
end

@testset "section levels: refuses heights other than :equal and :thickness" begin
    @test_throws "heights is :log; expected :equal or :thickness" _section_levels(
        LEVEL_STACK, :log
    )
end

@testset "section levels: `:true`, read as the Bool `true`, is refused by name" begin
    @test_throws "heights is true; expected :equal or :thickness" _section_levels(
        LEVEL_STACK, :true
    )
end

@testset "section levels: a stack with every Layer held draws no band" begin
    stack = stack_geometry(
        [AARegion(AARect(0, 0, 1, 1))],
        [1],
        [(name=:AIR, bottom=0.0, thickness=1.0, fixed=true)],
    )
    (; bands, held) = _section_levels(stack, :equal)
    @test isnan(only(bands).top) && isnan(only(held))
end

@testset "an Interface over a held Layer is drawn at the bottom of the one above" begin
    stack = stack_geometry(
        [AARegion(AARect(0, 0, 1, 1)), AARegion(AARect(0, 0, 1, 1))],
        [1, 2],
        [
            (name=:CASE_AIR, bottom=-1.0, thickness=1.0, fixed=true),
            (name=:DIE, bottom=0.0, thickness=0.5, fixed=false),
        ],
    )
    levels = _section_levels(stack, :equal)
    @test _interface_heights([(lower=1, upper=2, thickness=0.1)], levels) ≈
        [levels.bands[2].bottom]
end

@testset "the chip's Interfaces, the lower Layer first" begin
    interfaces = _chip_interfaces(SECTION_CHIP.chip)
    @test interfaces ==
        [(lower=2, upper=3, thickness=0.02), (lower=3, upper=4, thickness=1.0)]
end

@testset "an Interface under a held Layer is drawn at the top of the one below" begin
    levels = _section_levels(LEVEL_STACK, :equal)
    heights = _interface_heights(_chip_interfaces(SECTION_CHIP.chip), levels)
    @test heights ≈ [levels.bands[2].top, levels.bands[3].top]
end

@testset "section x range: a margin each side, wider on the right; (0, 1) for none" begin
    @test all(_section_xrange(["a" => [10.0, 20.0, NaN]]) .≈ (9.0, 26.0))
    @test all(_section_xrange(["a" => [5.0, 5.0]]) .≈ (4.5, 8.0))  # a span of one
    @test _section_xrange(["a" => [NaN]]) == (0.0, 1.0)
    @test _section_xrange(Pair{String,Vector{Float64}}[]) == (0.0, 1.0)
end

@testset "a difference is written in K for °C or K, in the unit shown otherwise" begin
    @test _difference_unit(CalvanaPlots.TEMPERATURE) == "K"
    @test _difference_unit(CalvanaPlots.POWER) == "W"
    @test _difference_unit(nothing) == ""
    fahrenheit = CalvanaPlots.Quantity(:temperature, "Temperature", "°F", 1.8, -459.67)
    @test _difference_unit(fahrenheit) == "°F"  # was K, for a difference 1.8 times as large
end

@testset "short numbers: three significant digits, no trailing .0" begin
    @test _short_number(5.0) == "5"
    @test _short_number(0.1) == "0.1"
    @test _short_number(21.349) == "21.3"
    @test _short_number(1.0e19) == "1.0e19"  # past an Int, it threw an InexactError
end
