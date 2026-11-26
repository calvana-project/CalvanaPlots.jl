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

@testset "a metric's name finds its standard quantity" begin
    @test CalvanaPlots._standard_quantity(:temperature) === CalvanaPlots.TEMPERATURE
    @test CalvanaPlots._standard_quantity(:power) === nothing
    @test CalvanaPlots._standard_quantity(nothing) === nothing
end

@testset "a quantity named by a Symbol, as before Quantity, is refused" begin
    @test_throws "quantity is :temperature; expected a Quantity" CalvanaPlots._check_quantity(
        :temperature
    )
    @test CalvanaPlots._check_quantity(nothing) === nothing
end
