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
    @test look(CalvanaPlots.TEMPERATURE).range == (0.0, 120.0)
    @test look(CalvanaPlots.TEMPERATURE).colormap === :turbo
    @testset "heat made and heat leaving are coloured apart" begin
        @test look(CalvanaPlots.HEAT_FLUX).colormap !==
            look(CalvanaPlots.POWER_DENSITY).colormap
    end
    @testset "a difference and a margin are centred on zero" begin
        @test look(CalvanaPlots.TEMPERATURE_DIFFERENCE).centre == 0
        @test look(CalvanaPlots.MARGIN).centre == 0
    end
end
