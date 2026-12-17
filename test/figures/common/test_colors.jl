# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using CalvanaEngine.Vocabulary: VoltageDomain

@testset "the colour range, in order of precedence" begin
    values = [60.0, 90.0, 25.0]
    range(given, quantity, relative; drawn=[1, 2]) =
        CalvanaPlots._color_range(view(values, drawn), given, quantity, relative)

    @testset "a range given wins over everything" begin
        @test range((10, 20), CalvanaPlots.TEMPERATURE, true) == (10.0, 20.0)
    end
    @testset "a quantity spans its range, whatever the values" begin
        @test range(nothing, CalvanaPlots.TEMPERATURE, false) == (0.0, 120.0)
    end
    @testset "a fixed range spans the same temperatures in any unit shown" begin
        fahrenheit = CalvanaPlots.Quantity(:temperature; unit="°F")
        low, high = range(nothing, fahrenheit, false)
        @test low ≈ 32 && high ≈ 248
    end
    @testset "plain numbers take a fixed range as it is given" begin
        @test CalvanaPlots._shown_range((10, 20), nothing) == (10.0, 20.0)
    end
    @testset "relative spans the Tiles drawn, and is the default" begin
        @test range(nothing, CalvanaPlots.TEMPERATURE, true) == (60.0, 90.0)
        @test range(nothing, nothing, false) == (60.0, 90.0)
        @test range(nothing, nothing, false; drawn=[1, 2, 3]) == (25.0, 90.0)
    end
    @testset "over a span given, such as several plots' linked" begin
        span = (; low=10.0, high=30.0)
        @test CalvanaPlots._color_range(span, nothing, CalvanaPlots.POWER, false) ==
            (10.0, 30.0)
        @test CalvanaPlots._color_range(span, nothing, CalvanaPlots.TEMPERATURE, false) ==
            (0.0, 120.0)
    end
    @testset "relative skips a NaN, and survives no value or one value" begin
        @test CalvanaPlots._color_range([60.0, NaN], nothing, nothing, false) ==
            (60.0, 61.0)
        @test CalvanaPlots._color_range([NaN], nothing, nothing, false) == (0.0, 1.0)
    end
    @testset "a quantity the style gives no fixed range leaves it to the values" begin
        @test range(nothing, CalvanaPlots.POWER, false) == (60.0, 90.0)
    end
    @testset "a quantity the style does not name leaves it to the values" begin
        tens = CalvanaPlots.Quantity(:tens)
        @test range(nothing, tens, false) == (60.0, 90.0)
    end
end

@testset "a difference's range is symmetric about zero" begin
    difference = CalvanaPlots.TEMPERATURE_DIFFERENCE
    centred(values) = CalvanaPlots._color_range(values, nothing, difference, false)
    @test centred([-2.0, 5.0]) == (-5.0, 5.0)
    @test centred([-5.0, 2.0]) == (-5.0, 5.0)
    @test centred([1.0, 3.0]) == (-3.0, 3.0)
    @testset "about the centre the style gives, whatever it is" begin
        @test CalvanaPlots._spanned_range(1.0, 3.0, 10.0) == (1.0, 19.0)
    end
    @testset "no value, or only zero, spans one either side" begin
        @test centred([NaN]) == (-1.0, 1.0)
        @test centred([0.0]) == (-1.0, 1.0)
    end
    @test CalvanaPlots._color_range([-2.0, 5.0], nothing, CalvanaPlots.MARGIN, false) ==
        (-5.0, 5.0)
end

@testset "relative colours skip an infinite value" begin
    @test CalvanaPlots._color_range([60.0, Inf, 90.0], nothing, nothing, false) ==
        (60.0, 90.0)
    @testset "any collection of numbers: a matrix, integers" begin
        @test CalvanaPlots._color_range([1 4; -Inf 2], nothing, nothing, false) ==
            (1.0, 4.0)
        @test CalvanaPlots._color_range([3, 7], nothing, nothing, false) == (3.0, 7.0)
    end
end

@testset "categories take their order by name, unless one is given" begin
    order(categories, given=nothing) = CalvanaPlots._category_order(categories, given)
    @test order([:B, :A, nothing, :B]) == (; names=["A", "B"], indices=[2, 1, 0, 2])
    @testset "an order given comes first, the rest sorted after it" begin
        @test order([:B, :A, :C], [:C]).names == ["C", "A", "B"]
    end
    @testset "a domain is named by its name" begin
        domain = VoltageDomain(:VDD)
        @test order([domain]).names == ["VDD"]
    end
    @testset "a number is named as itself" begin
        @test order([2, 1, nothing]).names == ["1", "2"]
    end
end
