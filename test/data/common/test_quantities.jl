# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

@testset "a quantity converts values from the engine's unit into the unit shown" begin
    @test CalvanaPlots._to_shown_unit!([273.15, 373.15], CalvanaPlots.TEMPERATURE) ==
        [0.0, 100.0]
    @testset "in place, and not at all with no quantity" begin
        values = [1.0, 2.0]
        @test CalvanaPlots._to_shown_unit!(values, nothing) === values == [1.0, 2.0]
        @test CalvanaPlots._to_shown_unit!(values, CalvanaPlots.TEMPERATURE) === values
    end
end

@testset "a conversion scales first, then adds the offset" begin
    fahrenheit = CalvanaPlots.Quantity(:temperature, "Temperature", "°F", 1.8, -459.67)
    @test CalvanaPlots._to_shown_unit!([273.15, 373.15], fahrenheit) ≈ [32.0, 212.0]
end

@testset "a metric's name finds its standard quantity" begin
    @testset "$(quantity.name)" for quantity in (
        CalvanaPlots.TEMPERATURE,
        CalvanaPlots.POWER,
        CalvanaPlots.POWER_DENSITY,
        CalvanaPlots.HEAT_FLUX,
        CalvanaPlots.TEMPERATURE_DIFFERENCE,
        CalvanaPlots.MARGIN,
        CalvanaPlots.ENERGY,
    )
        @test CalvanaPlots._standard_quantity(quantity.name) === quantity
    end
    @test CalvanaPlots._standard_quantity(:temperature) === CalvanaPlots.TEMPERATURE
    @test CalvanaPlots._standard_quantity(:power) === CalvanaPlots.POWER
    @test CalvanaPlots._standard_quantity(:frequency) === nothing
    @test CalvanaPlots._standard_quantity(nothing) === nothing
end

@testset "a quantity named by a Symbol, as before Quantity, is refused" begin
    message = "quantity is :temperature; expected a Quantity"
    @test_throws message CalvanaPlots._check_quantity(:temperature)
    @test CalvanaPlots._check_quantity(nothing) === nothing
end

@testset "the standard quantities' labels, units and conversions" begin
    shown(value, quantity) = only(CalvanaPlots._to_shown_unit!([value], quantity))
    @testset "$(quantity.name)" for (quantity, label, unit, value, expected) in (
        (CalvanaPlots.TEMPERATURE, "Temperature", "°C", 373.15, 100.0),
        (CalvanaPlots.POWER, "Power", "W", 2.5, 2.5),
        (CalvanaPlots.POWER_DENSITY, "Power density", "W/mm²", 2.5e5, 0.25),
        (CalvanaPlots.HEAT_FLUX, "Heat flux", "W/mm²", 2.5e5, 0.25),
        (CalvanaPlots.TEMPERATURE_DIFFERENCE, "Temperature difference", "K", -3.5, -3.5),
        (CalvanaPlots.MARGIN, "Margin", "K", -3.5, -3.5),
        (CalvanaPlots.ENERGY, "Energy", "J", 7.0, 7.0),
    )
        @test (quantity.label, quantity.unit) == (label, unit)
        @test shown(value, quantity) ≈ expected
    end
end

@testset "how a quantity's values combine" begin
    @testset "$(quantity.name)" for (quantity, additive, worse) in (
        (CalvanaPlots.TEMPERATURE, false, :higher),
        (CalvanaPlots.POWER, true, :higher),
        (CalvanaPlots.POWER_DENSITY, false, :higher),
        (CalvanaPlots.HEAT_FLUX, false, :higher),
        (CalvanaPlots.TEMPERATURE_DIFFERENCE, false, :higher),
        (CalvanaPlots.MARGIN, false, :lower),
        (CalvanaPlots.ENERGY, true, :higher),
    )
        @test (quantity.additive, quantity.worse) == (additive, worse)
    end
    @testset "five arguments make a quantity with no direction" begin
        plain = CalvanaPlots.Quantity(:tens, "Tens", "", 1, 0)
        @test !plain.additive && plain.worse === :none
    end
    @testset "a way that is not higher, lower or none is refused" begin
        @test_throws "worse is :hgher" CalvanaPlots.Quantity(
            :x, "x", "", 1, 0; worse=:hgher
        )
        @test_throws ArgumentError CalvanaPlots.Quantity(:x, "x", "", 1, 0, false, :up)
    end
end

@testset "the default reduction follows how values combine" begin
    default = CalvanaPlots._default_reduction
    @test default(CalvanaPlots.POWER) === sum
    @test default(CalvanaPlots.TEMPERATURE) === maximum
    @test default(CalvanaPlots.MARGIN) === minimum
    @test default(CalvanaPlots.Quantity(:tens, "Tens", "", 1, 0)) === CalvanaPlots.mean
    @test default(nothing) === CalvanaPlots.mean
end

@testset "an axis showing a quantity is titled with its label and unit" begin
    @test CalvanaPlots._axis_label(CalvanaPlots.TEMPERATURE) == "Temperature (°C)"
    @test CalvanaPlots._axis_label(nothing) == ""
end
