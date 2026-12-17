# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using CalvanaPlots: _digits, _distinct_value_texts, _number_text, _value_text

@testset "a value is written with its quantity's unit, after one space" begin
    @test _value_text(85.0, CalvanaPlots.TEMPERATURE) == "85 °C"
    @test _value_text(2.5, CalvanaPlots.POWER) == "2.5 W"
    @testset "plain numbers and a unit that is empty take no unit and no space" begin
        @test _value_text(85.0, nothing) == "85"
        @test _value_text(7.0, CalvanaPlots.Quantity(:tens, "Tens", "", 1, 0)) == "7"
    end
    @testset "a unit's name alone, for a value of no quantity" begin
        @test _value_text(0.123456, "mm") == "0.123 mm"
    end
    @testset "a unit given in place of the quantity's, as a difference's" begin
        @test _value_text(4.0, CalvanaPlots.TEMPERATURE, :short; unit="K") == "4 K"
    end
end

@testset "the digits: one rule for every quantity, short and nominal 3, long 4" begin
    @test _value_text(21.349, CalvanaPlots.TEMPERATURE, :short) == "21.3 °C"
    @test _value_text(21.349, CalvanaPlots.TEMPERATURE, :nominal) == "21.3 °C"
    @test _value_text(21.349, CalvanaPlots.TEMPERATURE, :long) == "21.35 °C"
    @test _value_text(21.349, nothing) == "21.3"  # short where none is named
    @test _digits(CalvanaPlots.POWER, :long) == (; sigdigits=4)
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
    @testset "in decimals, as many more as tell them apart" begin
        @test _distinct_value_texts(100.0, 100.04, nothing; digits=(; digits=0)) ==
            ("100.00", "100.04")
        @test _distinct_value_texts(3.0, 3.0, nothing; digits=(; digits=1)) ==
            ("3.0", "3.0")
    end
end
