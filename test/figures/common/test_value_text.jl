# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using CalvanaPlots: _digits, _distinct_value_texts, _number_text, _value_text

@testset "a value is written with its quantity's unit, after one space" begin
    @test _value_text(85.0, CalvanaPlots.TEMPERATURE) == "85 °C"
    @test _value_text(2.5, CalvanaPlots.POWER) == "2.5 W"
    @testset "plain numbers and a unit that is empty take no unit and no space" begin
        @test _value_text(85.0, nothing) == "85"
        @test _value_text(7.0, CalvanaPlots.Quantity(:tens)) == "7"
    end
    @testset "a unit given in place of the quantity's" begin
        @test _value_text(4.0, CalvanaPlots.TEMPERATURE, :short; unit="K") == "4 K"
    end
end

@testset "a temperature's digits are decimals: 0 short, 1 nominal, 2 long" begin
    @test _value_text(85.04, CalvanaPlots.TEMPERATURE, :short) == "85 °C"
    @test _value_text(85.04, CalvanaPlots.TEMPERATURE, :nominal) == "85.0 °C"
    @test _value_text(85.04, CalvanaPlots.TEMPERATURE, :long) == "85.04 °C"
    @testset "in K as in °C" begin
        kelvin = CalvanaPlots._in_units(CalvanaPlots.TEMPERATURE, :engine)
        @test _value_text(358.191, kelvin, :long) == "358.19 K"
    end
end

@testset "a difference and a margin take 2, 3 and 4 significant digits" begin
    difference = CalvanaPlots.TEMPERATURE_DIFFERENCE
    @test _value_text(12.3, difference, :short) == "12 K"
    @test _value_text(0.1432, difference, :short) == "0.14 K"
    @test _value_text(0.1432, difference, :nominal) == "0.143 K"
    @test _value_text(0.1432, difference, :long) == "0.1432 K"
    @test _value_text(-3.456, CalvanaPlots.MARGIN, :short) == "-3.5 K"
    @test _value_text(0.1432, CalvanaPlots.MARGIN, :nominal) == "0.143 K"
    @test _value_text(0.1432, CalvanaPlots.MARGIN, :long) == "0.1432 K"
    @testset "with no prefix, 0.0014 K and not 1.4 mK" begin
        @test _value_text(0.0014, difference, :short) == "0.0014 K"
    end
end

@testset "a prefixed quantity takes its prefix, then 2, 3 and 4 significant digits" begin
    @test _value_text(0.0861, CalvanaPlots.POWER, :short) == "86 mW"
    @test _value_text(0.08612, CalvanaPlots.POWER, :nominal) == "86.1 mW"
    @test _value_text(0.08612, CalvanaPlots.POWER, :long) == "86.12 mW"
    @test _value_text(2.5, CalvanaPlots.POWER, :short) == "2.5 W"
    @test _value_text(-0.0861, CalvanaPlots.POWER, :short) == "-86 mW"
    @test _value_text(1234.0, CalvanaPlots.ENERGY, :short) == "1.2 kJ"
    @test _value_text(0.0025, CalvanaPlots.POWER_DENSITY, :short) == "2.5 mW/mm²"
    @test _value_text(0.0025, CalvanaPlots.HEAT_FLUX, :short) == "2.5 mW/mm²"
    @test _value_text(0.0, CalvanaPlots.POWER, :short) == "0 W"
    @testset "energy, power density and heat flux, nominal and long, as a power" begin
        @test _value_text(1234.4, CalvanaPlots.ENERGY, :nominal) == "1.23 kJ"
        @test _value_text(1234.4, CalvanaPlots.ENERGY, :long) == "1.234 kJ"
        @test _value_text(0.0025432, CalvanaPlots.POWER_DENSITY, :nominal) == "2.54 mW/mm²"
        @test _value_text(0.0025432, CalvanaPlots.POWER_DENSITY, :long) == "2.543 mW/mm²"
        @test _value_text(0.0025432, CalvanaPlots.HEAT_FLUX, :nominal) == "2.54 mW/mm²"
        @test _value_text(0.0025432, CalvanaPlots.HEAT_FLUX, :long) == "2.543 mW/mm²"
    end
    @testset "a length, such as a Layer's thickness, in metres" begin
        @test _value_text(7.0e-4, CalvanaPlots._LENGTH) == "700 µm"
        @test _value_text(5.04e-5, CalvanaPlots._LENGTH) == "50 µm"
        @test _value_text(7.0432e-4, CalvanaPlots._LENGTH, :nominal) == "704 µm"
        @test _value_text(7.0432e-4, CalvanaPlots._LENGTH, :long) == "704.3 µm"
        @testset "a length in the chip's own unit, which has no name, takes none" begin
            @test _value_text(0.002, CalvanaPlots._length_quantity(nothing)) == "0.002"
        end
    end
    @testset "a value rounded up to a thousand of its prefix takes the next" begin
        @test _value_text(0.9997, CalvanaPlots.POWER, :short) == "1 W"  # not 1000 mW
        @test _value_text(9.997e-4, CalvanaPlots.POWER, :short) == "1 mW"
        @test _value_text(0.9994, CalvanaPlots.POWER, :long) == "999.4 mW"
    end
end

@testset "plain numbers keep the style's digits: 3 significant short, 4 long" begin
    @test _value_text(21.349, nothing) == "21.3"
    @test _value_text(21.349, nothing, :nominal) == "21.3"
    @test _value_text(21.349, nothing, :long) == "21.35"
    @test _value_text(0.0861, nothing) == "0.0861"  # no prefix
    @test _digits(CalvanaPlots.Quantity(:tens), :long) == (; sigdigits=4)
    @testset "a look giving digits of its own takes them" begin
        look = (; digits=(; short=(; digits=0), nominal=(; digits=1), long=(; digits=2)))
        @test _digits(look, :nominal) == (; digits=1)
        @test _digits((; range=nothing), :short) == (; sigdigits=3)
    end
end

@testset "significant digits: no trailing .0, and Julia's form past them" begin
    @test _number_text(5.0, (; sigdigits=3)) == "5"
    @test _number_text(0.1, (; sigdigits=3)) == "0.1"
    @test _number_text(85.0, (; sigdigits=4)) == "85"  # the hover wrote 85.0
    @test _number_text(1.234567e-5, (; sigdigits=3)) == "1.23e-5"
    @test _number_text(1.0e19, (; sigdigits=3)) == "1.0e19"  # past an Int, it threw
end

@testset "decimals: every one written, none at zero decimals" begin
    @test _number_text(85.0, (; digits=1)) == "85.0"
    @test _number_text(85.04, (; digits=2)) == "85.04"
    @test _number_text(84.6, (; digits=0)) == "85"
    @test _number_text(2.0, (; digits=2)) == "2.00"
end

@testset "a value rounding to zero is written without a sign" begin
    @test _number_text(-0.04, (; digits=1)) == "0.0"
    @test _number_text(-0.0, (; sigdigits=3)) == "0"
end

@testset "two values written apart where they differ, with their unit" begin
    @test _distinct_value_texts(100.0, 100.4, nothing) == ("100", "100.4")
    @test _distinct_value_texts(2.5, 2.0, nothing) == ("2.5", "2")
    @test _distinct_value_texts(3.0, 3.0, nothing) == ("3", "3")
    @test _distinct_value_texts(100.0, 100.4, CalvanaPlots.POWER) == ("100 W", "100.4 W")
    @testset "each with its own prefix" begin
        @test _distinct_value_texts(0.0995, 0.1, CalvanaPlots.POWER) ==
            ("99.5 mW", "100 mW")
    end
    @testset "in decimals, as many more as tell them apart" begin
        @test _distinct_value_texts(100.0, 100.04, nothing; digits=(; digits=0)) ==
            ("100.00", "100.04")
        @test _distinct_value_texts(3.0, 3.0, nothing; digits=(; digits=1)) ==
            ("3.0", "3.0")
    end
    @testset "with no more than 8 significant digits, the tolerance's" begin
        @test _distinct_value_texts(1.0, 1.0000002, nothing) == ("1", "1.0000002")
        # Apart by more than the tolerance, but alike at 8 digits: it wrote 1.00000002.
        @test _distinct_value_texts(1.0, 1.00000002, nothing) == ("1", "1")
        @testset "decimals up to 8 significant digits of the larger" begin
            tiny = _distinct_value_texts(1e-20, 2e-20, nothing; digits=(; digits=0))
            @test tiny == ("0.00000000000000000001", "0.00000000000000000002")
        end
    end
    @testset "two values the same within the tolerance are written alike" begin
        @test _distinct_value_texts(100.0, 100.000001, CalvanaPlots.POWER) ==
            ("100 W", "100 W")
        # Either side of a rounding edge, at no decimals 1 and 2.
        @test _distinct_value_texts(
            1.4999999995, 1.5000000005, nothing; digits=(; digits=0)
        ) == ("1", "1")
    end
end

@testset "a hover writes none for a value that is not finite, infinite included" begin
    stack = stack_geometry(
        [AARegion(AARect(0, 0, 1, 1)), AARegion(AARect(1, 0, 2, 1))],
        [1, 1],
        [(name=:DIE, bottom=0.0, thickness=0.1, fixed=false)],
    )
    label(values) =
        CalvanaPlots._tile_label(first(stack), 1, values, CalvanaPlots.TEMPERATURE)
    @test label([Inf, 3.0]) == "Tile 1, DIE\nno Leaf\nTemperature none"
    @test label([NaN, 3.0]) == "Tile 1, DIE\nno Leaf\nTemperature none"
    @test label([85.04, 3.0]) == "Tile 1, DIE\nno Leaf\nTemperature 85.04 °C"
end

@testset "a value not finite beside a finite one, in decimals, is written, not thrown" begin
    # The cap on decimals took the logarithm of an infinite value: an InexactError.
    @test _distinct_value_texts(NaN, 1.0, nothing; digits=(; digits=0)) == ("NaN", "1")
    @test _distinct_value_texts(Inf, 2.0, CalvanaPlots.POWER; digits=(; digits=0)) ==
        ("Inf W", "2 W")
    @test _distinct_value_texts(Inf, 1.0, nothing) == ("Inf", "1")
    @test _distinct_value_texts(Inf, Inf, nothing) == ("Inf", "Inf")
end

@testset "decimals stop at 8 significant digits of the larger, as it is shown" begin
    # Nine would tell these two apart: 1.00000000 and 1.00000002.
    @test _distinct_value_texts(1.0, 1.00000002, nothing; digits=(; digits=0)) ==
        ("1.0000000", "1.0000000")
    # Counted on the raw value, 2e-5, it would be 12 decimals, not 6 of 20 µW.
    @test _distinct_value_texts(
        2e-5, 2.000000032e-5, CalvanaPlots.POWER; digits=(; digits=0)
    ) == ("20.000000 µW", "20.000000 µW")
end
