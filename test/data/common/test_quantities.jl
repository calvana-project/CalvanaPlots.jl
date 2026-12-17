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
    fahrenheit = CalvanaPlots.Quantity(
        :temperature, "Temperature", "°F", 1.8, -459.67; engine_unit="K"
    )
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
        @test_throws ArgumentError CalvanaPlots.Quantity(:x, "x", "", "", 1, 0, false, :up)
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

@testset "which way is worse: the quantity's, and none for plain numbers" begin
    @test CalvanaPlots._worse(CalvanaPlots.TEMPERATURE) === :higher
    @test CalvanaPlots._worse(CalvanaPlots.MARGIN) === :lower
    @test CalvanaPlots._worse(CalvanaPlots.Quantity(:tens, "Tens", "", 1, 0)) === :none
    @test CalvanaPlots._worse(nothing) === :none
end

@testset "a difference is written in K for °C or K, in the unit shown otherwise" begin
    @test CalvanaPlots._difference_unit(CalvanaPlots.TEMPERATURE) == "K"
    @test CalvanaPlots._difference_unit(CalvanaPlots.POWER) == "W"
    @test CalvanaPlots._difference_unit(nothing) == ""
    fahrenheit = CalvanaPlots.Quantity(
        :temperature, "Temperature", "°F", 1.8, -459.67; engine_unit="K"
    )
    @test CalvanaPlots._difference_unit(fahrenheit) == "°F"  # was K, a degree 1.8 times as large
    @testset "in the engine's units, a temperature's difference is in K" begin
        kelvin = CalvanaPlots._in_units(CalvanaPlots.TEMPERATURE, :engine)
        @test CalvanaPlots._difference_unit(kelvin) == "K"
    end
    @testset "any unit offset from its engine's, of the same size, by the engine's" begin
        celsius = CalvanaPlots.Quantity(:heat, "Heat", "°C", 1, -273.15; engine_unit="K")
        # It was °C: only a quantity named temperature was known.
        @test CalvanaPlots._difference_unit(celsius) == "K"
    end
end

@testset "the engine's unit, left out, is the unit shown, where nothing converts" begin
    @test CalvanaPlots.POWER.engine_unit == "W"
    @test CalvanaPlots.TEMPERATURE.engine_unit == "K"
    @test CalvanaPlots.POWER_DENSITY.engine_unit == "W/m²"
    @test CalvanaPlots.HEAT_FLUX.engine_unit == "W/m²"
    @test CalvanaPlots.Quantity(:tens, "Tens", "", 1, 0).engine_unit == ""
    @testset "left out of a quantity that converts, it is refused" begin
        @test_throws "Slack converts from the engine's unit, with scale 1.0e9 and offset " *
            "0.0; give engine_unit" CalvanaPlots.Quantity(:slack, "Slack", "ns", 1e9, 0)
        @test_throws "give engine_unit" CalvanaPlots.Quantity(:x, "X", "°C", 1, -273.15)
    end
end

@testset "a quantity in the plot's units is itself; in the engine's, unconverted" begin
    @test CalvanaPlots._in_units(CalvanaPlots.TEMPERATURE, :plot) ===
        CalvanaPlots.TEMPERATURE
    kelvin = CalvanaPlots._in_units(CalvanaPlots.TEMPERATURE, :engine)
    @test (kelvin.unit, kelvin.engine_unit, kelvin.scale, kelvin.offset) ==
        ("K", "K", 1.0, 0.0)
    @test (kelvin.name, kelvin.label, kelvin.additive, kelvin.worse) ==
        (:temperature, "Temperature", false, :higher)
    @test CalvanaPlots._in_units(CalvanaPlots.POWER_DENSITY, :engine).unit == "W/m²"
    @test CalvanaPlots._in_units(nothing, :engine) === nothing
    @testset "units neither :plot nor :engine are refused, nothing among them" begin
        @test_throws "units is :si; expected :plot or :engine" CalvanaPlots._in_units(
            CalvanaPlots.POWER, :si
        )
        @test_throws "units is nothing" CalvanaPlots._in_units(nothing, nothing)
    end
end
