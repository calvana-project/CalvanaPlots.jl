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
    @testset "by a conversion looked up once" begin
        conversion = CalvanaPlots._from_engine(:temperature, "°C")
        @test CalvanaPlots._to_shown_unit!([273.15, 373.15], conversion) == [0.0, 100.0]
    end
end

@testset "a conversion scales first, then adds the offset" begin
    fahrenheit = CalvanaPlots.Quantity(:temperature; unit="°F")
    @test CalvanaPlots._to_shown_unit!([273.15, 373.15], fahrenheit) ≈ [32.0, 212.0]
end

@testset "the seam: what the engine gives a quantity in, and into what it converts" begin
    from = CalvanaPlots._from_engine
    @test from(:temperature, "°C") == (; unit="K", factor=1.0, offset=-273.15)
    @test from(:temperature, "K") == (; unit="K", factor=1.0, offset=0.0)
    @test from(:power_density, "W/mm²") == (; unit="W/m²", factor=1e-6, offset=0.0)
    @test from(:energy, "J") == (; unit="J", factor=1.0, offset=0.0)
    @testset "a quantity the engine does not give is taken in the unit shown" begin
        @test from(:slack, "ns") == (; unit="ns", factor=1.0, offset=0.0)
    end
    @testset "a length is in the chip's unit, metres_per_unit metres" begin
        @test from(:length, "m"; metres_per_unit=1e-6) ==
            (; unit="", factor=1e-6, offset=0.0)
        @test from(:length, "") == (; unit="", factor=1.0, offset=0.0)
        @test_throws "quantity is a length in \"m\", named :length" from(:length, "m")
    end
    @testset "a unit it holds no conversion into is refused" begin
        @test_throws "unit is \"kW\"; the engine gives power in \"W\", and a figure " *
            "shows it in \"W\"" from(:power, "kW")
    end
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
    @testset "named by the keyword it was given as" begin
        message = "ArgumentError: level_quantity is :rpm; expected a Quantity"
        @test_throws message CalvanaPlots._check_quantity(:rpm, :level_quantity)
    end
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
    @testset "the name alone makes a quantity with no direction, labelled by it" begin
        plain = CalvanaPlots.Quantity(:heat_rate)
        @test (plain.label, plain.unit) == ("Heat rate", "")
        @test !plain.additive && plain.worse === :none
    end
    @testset "a quantity the engine gives is in the engine's unit, left out" begin
        @test CalvanaPlots.Quantity(:power).unit == "W"
        @test CalvanaPlots.Quantity(:temperature).unit == "K"
        @test CalvanaPlots.Quantity(:heat_flux).unit == "W/m²"
    end
    @testset "only the name is positional" begin
        @test_throws MethodError CalvanaPlots.Quantity(:x, "x", "", false, :none)
    end
    @testset "shown as its keyword call, which reads back as the same quantity" begin
        # It was shown as the positional call, which no constructor takes.
        @test repr(CalvanaPlots.POWER; context=:module => CalvanaPlots) ==
            "Quantity(:power; label=\"Power\", unit=\"W\", additive=true, worse=:higher)"
        @testset "$(quantity.name)" for quantity in (
            CalvanaPlots.TEMPERATURE,
            CalvanaPlots.POWER,
            CalvanaPlots.POWER_DENSITY,
            CalvanaPlots.HEAT_FLUX,
            CalvanaPlots.TEMPERATURE_DIFFERENCE,
            CalvanaPlots.MARGIN,
            CalvanaPlots.ENERGY,
            CalvanaPlots.Quantity(:slack; unit="ns", worse=:lower),
        )
            @test Core.eval(@__MODULE__, Meta.parse(repr(quantity))) == quantity
        end
    end
    @testset "a way that is not higher, lower or none is refused" begin
        @test_throws "worse is :hgher" CalvanaPlots.Quantity(:x; worse=:hgher)
    end
    @testset "a unit the engine's values do not convert into is refused" begin
        message =
            "unit is \"degC\"; the engine gives temperature in \"K\", and a " *
            "figure shows it in \"K\", \"°C\" or \"°F\""
        @test_throws message CalvanaPlots.Quantity(:temperature; unit="degC")
        @test_throws "unit is \"\"" CalvanaPlots.Quantity(:power; unit="")
    end
end

@testset "the default reduction follows how values combine" begin
    default = CalvanaPlots._default_reduction
    @test default(CalvanaPlots.POWER) === sum
    @test default(CalvanaPlots.TEMPERATURE) === maximum
    @test default(CalvanaPlots.MARGIN) === minimum
    @test default(CalvanaPlots.Quantity(:tens)) === CalvanaPlots.mean
    @test default(nothing) === CalvanaPlots.mean
end

@testset "an axis showing a quantity is titled with its label and unit" begin
    @test CalvanaPlots._axis_label(CalvanaPlots.TEMPERATURE) == "Temperature (°C)"
    @test CalvanaPlots._axis_label(nothing) == ""
    @testset "a quantity of no unit by its label alone, not with empty brackets" begin
        @test CalvanaPlots._axis_label(CalvanaPlots.Quantity(:count)) == "Count"
    end
end

@testset "which way is worse: the quantity's, and none for plain numbers" begin
    @test CalvanaPlots._worse(CalvanaPlots.TEMPERATURE) === :higher
    @test CalvanaPlots._worse(CalvanaPlots.MARGIN) === :lower
    @test CalvanaPlots._worse(CalvanaPlots.Quantity(:tens)) === :none
    @test CalvanaPlots._worse(nothing) === :none
end

@testset "a difference is written in K for °C or K, in the unit shown otherwise" begin
    @test CalvanaPlots._difference_unit(CalvanaPlots.TEMPERATURE) == "K"
    @test CalvanaPlots._difference_unit(CalvanaPlots.POWER) == "W"
    @test CalvanaPlots._difference_unit(nothing) == ""
    fahrenheit = CalvanaPlots.Quantity(:temperature; unit="°F")
    # It was K, a degree 1.8 times as large.
    @test CalvanaPlots._difference_unit(fahrenheit) == "°F"
    @testset "in the engine's units, a temperature's difference is in K" begin
        kelvin = CalvanaPlots._in_units(CalvanaPlots.TEMPERATURE, :engine)
        @test CalvanaPlots._difference_unit(kelvin) == "K"
    end
    @testset "a quantity the engine does not give, in its own unit" begin
        @test CalvanaPlots._difference_unit(CalvanaPlots.Quantity(:heat; unit="°C")) == "°C"
    end
end

@testset "a difference of temperatures is a temperature difference; of others, itself" begin
    difference = CalvanaPlots._difference_quantity(CalvanaPlots.TEMPERATURE)
    @test (difference.name, difference.label, difference.unit) ==
        (:temperature_difference, "Temperature difference", "K")
    fahrenheit = CalvanaPlots.Quantity(:temperature; unit="°F")
    @test CalvanaPlots._difference_quantity(fahrenheit).unit == "°F"
    @test CalvanaPlots._difference_quantity(CalvanaPlots.POWER) == CalvanaPlots.POWER
    @test CalvanaPlots._difference_quantity(nothing) === nothing
end

@testset "a quantity in the plot's units is itself; in the engine's, unconverted" begin
    @test CalvanaPlots._in_units(CalvanaPlots.TEMPERATURE, :plot) ===
        CalvanaPlots.TEMPERATURE
    kelvin = CalvanaPlots._in_units(CalvanaPlots.TEMPERATURE, :engine)
    @test (kelvin.name, kelvin.label, kelvin.unit, kelvin.additive, kelvin.worse) ==
        (:temperature, "Temperature", "K", false, :higher)
    @test CalvanaPlots._in_units(CalvanaPlots.POWER_DENSITY, :engine).unit == "W/m²"
    @test CalvanaPlots._in_units(CalvanaPlots.Quantity(:slack; unit="ns"), :engine).unit ==
        "ns"
    @test CalvanaPlots._in_units(nothing, :engine) === nothing
    @testset "units neither :plot nor :engine are refused, nothing among them" begin
        @test_throws "units is :si; expected :plot or :engine" CalvanaPlots._in_units(
            CalvanaPlots.POWER, :si
        )
        @test_throws "units is nothing" CalvanaPlots._in_units(nothing, nothing)
    end
end

@testset "a length is in metres where the chip's unit is known, its own otherwise" begin
    @test CalvanaPlots._length_quantity(1e-6) === CalvanaPlots._LENGTH
    @test CalvanaPlots._LENGTH.unit == "m"
    @test CalvanaPlots._length_quantity(nothing).unit == ""
end
