# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

@testset "every standard quantity has a look of its own in the style" begin
    @testset "$(quantity.name)" for quantity in CalvanaPlots._STANDARD_QUANTITIES
        @test haskey(CalvanaPlots._STYLE.quantities, quantity.name)
        @test CalvanaPlots._look(quantity) === CalvanaPlots._STYLE.quantities[quantity.name]
    end
end

@testset "a quantity the style does not name, and plain numbers, take the other look" begin
    tens = CalvanaPlots.Quantity(:tens, "Tens", "", 1, 0)
    @test CalvanaPlots._look(tens) === CalvanaPlots._STYLE.other_quantity
    @test CalvanaPlots._look(nothing) === CalvanaPlots._STYLE.other_quantity
end

@testset "the looks the owner chose" begin
    look = CalvanaPlots._look
    @test look(CalvanaPlots.TEMPERATURE).range == (273.15, 393.15)  # 0 to 120 °C
    @testset "$(quantity.name) is drawn through $colormap" for (quantity, colormap) in (
        (CalvanaPlots.TEMPERATURE, :turbo),
        (CalvanaPlots.POWER, :viridis),
        (CalvanaPlots.POWER_DENSITY, :plasma),
        (CalvanaPlots.HEAT_FLUX, :cividis),
        (CalvanaPlots.TEMPERATURE_DIFFERENCE, :balance),
        (CalvanaPlots.MARGIN, :RdBu),
        (CalvanaPlots.ENERGY, :viridis),
    )
        @test look(quantity).colormap === colormap
    end
    @testset "only temperature has a fixed range" begin
        fixed = [
            q.name for q in CalvanaPlots._STANDARD_QUANTITIES if look(q).range !== nothing
        ]
        @test fixed == [:temperature]
    end
    @testset "heat made and heat leaving are coloured apart" begin
        @test look(CalvanaPlots.HEAT_FLUX).colormap !==
            look(CalvanaPlots.POWER_DENSITY).colormap
    end
    @testset "a difference and a margin are centred on zero" begin
        @test look(CalvanaPlots.TEMPERATURE_DIFFERENCE).centre == 0
        @test look(CalvanaPlots.MARGIN).centre == 0
    end
end

@testset "the marks' numbers the owner chose" begin
    style = CalvanaPlots._STYLE
    @test style.line_width == 1.5
    @test style.compared_linestyle === :dash && style.compared_alpha == 0.5
    @test style.reference_linestyle === :dot
    @test style.limit_linestyle === :dot && style.limit_color === :black
    @test style.band_alpha == 0.2
    @test style.crowded_alpha == 0.4
    @test style.markersize == 6
    @test style.no_value === :gray75
end

@testset "a written name is cut past the style's width, at its font size" begin
    fitted = CalvanaPlots._fitted_name
    @test fitted("GPU", 12) == "GPU"
    keep = floor(
        Int, CalvanaPlots._STYLE.name_max_width / (CalvanaPlots._STYLE.glyph_width * 12)
    )
    long = repeat("x", keep + 5)
    @test length(fitted(long, 12)) == keep && endswith(fitted(long, 12), "…")
    @test length(fitted(long, 24)) < length(fitted(long, 12))  # larger type, fewer letters
    @test fitted(long, 10_000) == "x…"  # one letter kept at least
end
