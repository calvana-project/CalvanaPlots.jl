# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

@testset "the colour range, in order of precedence" begin
    values = [60.0, 90.0, 25.0]
    range(given, quantity, relative; drawn=[1, 2]) =
        CalvanaPlots._color_range(values, drawn, given, quantity, relative)

    @testset "a range given wins over everything" begin
        @test range((10, 20), :temperature, true) == (10.0, 20.0)
    end
    @testset "a quantity spans its standard range, whatever the values" begin
        @test range(nothing, :temperature, false) == (0.0, 120.0)
    end
    @testset "relative spans the Tiles drawn, and is the default" begin
        @test range(nothing, :temperature, true) == (60.0, 90.0)
        @test range(nothing, nothing, false) == (60.0, 90.0)
        @test range(nothing, nothing, false; drawn=[1, 2, 3]) == (25.0, 90.0)
    end
    @testset "relative skips a NaN, and survives no value or one value" begin
        @test CalvanaPlots._color_range([60.0, NaN], [1, 2], nothing, nothing, false) ==
            (60.0, 61.0)
        @test CalvanaPlots._color_range([NaN], [1], nothing, nothing, false) == (0.0, 1.0)
    end
    @testset "refuses a quantity with no standard range, listing those known" begin
        @test_throws ":power; expected one of :temperature" range(nothing, :power, false)
    end
end

@testset "relative colours skip an infinite value" begin
    @test CalvanaPlots._color_range(
        [60.0, Inf, 90.0], [1, 2, 3], nothing, nothing, false
    ) == (60.0, 90.0)
end
