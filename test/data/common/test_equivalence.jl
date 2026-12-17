# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using CalvanaPlots: _equivalent, _EQUIVALENT_DIGITS

@testset "two numbers are the same within √eps of the larger" begin
    @test _equivalent(1.0, 1.0 + 1e-8)
    @test !_equivalent(1.0, 1.0 + 2e-8)
    @test _equivalent(1e6, 1e6 + 1e-3)
    @test !_equivalent(0.0, 1e-30)  # relative: nothing is the same as zero but zero
    @test _EQUIVALENT_DIGITS == 8
end

@testset "within √eps of a scale, where one is given, and of it alone" begin
    @test _equivalent(0.0, 1e-9; scale=1.0)
    @test !_equivalent(0.0, 1e-7; scale=1.0)
    # A narrow window far from zero: within the larger's tolerance, apart in the window's.
    @test _equivalent(1000.0, 1000.0 + 1e-6)
    @test !_equivalent(1000.0, 1000.0 + 1e-6; scale=1e-6)
end

@testset "a scale given is the tolerance's scale, however large" begin
    @test _equivalent(0.0, 1e-6; scale=1e3)
    @test !_equivalent(0.0, 1e-6; scale=1.0)
end
