# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

@testset "each element's value at a moment" begin
    values = [1.0 5.0 3.0; 4.0 2.0 6.0]  # two elements, three Steps
    moment(m) = CalvanaPlots._moment_values(values, m)
    @test moment(:peak) == [5.0, 6.0]
    @test moment(:trough) == [1.0, 2.0]
    @test moment(:average) == [3.0, 4.0]
    @test moment(:last) == [3.0, 6.0]
    @test moment(2) == [5.0, 2.0]
    @testset "every element at the Step of the largest total" begin
        @test moment(:total_peak) == [3.0, 6.0]  # totals 5, 7, 9
        @test CalvanaPlots._moment_values([1.0 2.0 0.0; 2.0 1.0 0.0], :total_peak) ==
            [1.0, 2.0]  # a tie of 3 and 3 goes to the earlier Step
        @test CalvanaPlots._moment_values([-5.0 -1.0 -3.0], :total_peak) == [-1.0]
    end
end

@testset "a peak is the largest value, not the worst" begin
    # A margin is worse lower; its peak is still its largest value, and its trough the
    # worst.
    margins = [12.0 3.0 7.0]
    @test CalvanaPlots._moment_values(margins, :peak) == [12.0]
    @test CalvanaPlots._moment_values(margins, :trough) == [3.0]
end

@testset "a value that is not finite takes no part" begin
    values = [40.0 90.0 NaN 60.0; NaN NaN NaN NaN; 1.0 Inf 2.0 -Inf]
    moment(m) = CalvanaPlots._moment_values(values, m)
    @test moment(:peak)[1] == 90.0
    @test moment(:trough)[1] == 40.0
    @test moment(:average)[1] ≈ 190 / 3
    @test isequal(moment(:last), [60.0, NaN, 2.0])
    @test all(isnan, (moment(m)[2] for m in (:peak, :trough, :average, :last)))
    @testset "a Step's own values are given as they are" begin
        @test isequal(moment(3), [NaN, NaN, 2.0])
        # Totals of finite values: 41, 90, 2, 60; the second Step, with its Inf.
        @test isequal(moment(:total_peak), [90.0, NaN, Inf])
    end
    @testset "values of no Step" begin
        @test all(isnan, CalvanaPlots._moment_values(zeros(2, 0), :peak))
        @test length(CalvanaPlots._moment_values(zeros(2, 0), :total_peak)) == 2
    end
end

@testset "a computed column is read once per Step" begin
    calls = Ref(0)
    column(step) = (calls[] += 1; [Float64(step), -Float64(step)])
    @test CalvanaPlots._moment_values(column, 4, :peak) == [4.0, -1.0]
    @test calls[] == 4
    calls[] = 0
    @test CalvanaPlots._moment_values(column, 4, :total_peak) == [1.0, -1.0]
    @test calls[] == 5
end

@testset "a moment not among those named is refused" begin
    power, temperature = CalvanaPlots.POWER, CalvanaPlots.TEMPERATURE
    check(m) = CalvanaPlots._check_moment(m, 3, power)
    @test all(isnothing, check.((:peak, :trough, :average, :last, :total_peak, 3)))
    @test_throws "moment is 0" check(0)
    @test_throws "moment is 4" check(4)
    @test_throws "moment is true" check(true)
    @test_throws "moment is :hottest" check(:hottest)
    @test_throws "the run has no Step" CalvanaPlots._check_moment(:peak, 0, power)
    @testset "a total of a quantity that does not add up" begin
        @test_throws "temperature does not add up" CalvanaPlots._check_moment(
            :total_peak, 3, temperature
        )
        @test CalvanaPlots._check_moment(:peak, 3, temperature) === nothing
    end
end

@testset "a time is the Step ending nearest to it" begin
    times = [0.5, 1.0, 1.5]  # the ends of three Steps, in s
    step(t) = CalvanaPlots._step_at(times, t)
    @test step(0.5) == 1
    @test step(0.7) == 1
    @test step(0.8) == 2
    @test step(0.75) == 1  # equally near: the earlier
    @test step(1.5) == 3
    @test step(1) == 2  # an integer time is a time, in s
    @testset "a time outside the run is refused" begin
        @test_throws "outside the run" step(0.49)
        @test_throws "outside the run" step(1.51)
        @test_throws "no Step" CalvanaPlots._step_at(Float64[], 0.0)
    end
    @testset "a time that is not a finite number is refused" begin
        @test_throws "expected a finite number of seconds" step(NaN)
        @test_throws "expected a finite number of seconds" step(Inf)
        @test_throws "expected a finite number of seconds" step(true)
        @test_throws "expected a finite number of seconds" step(:last)
        @test_throws "expected a finite number of seconds" step(1.0 + 0.0im)
    end
end

@testset "a moment or a time, exactly one" begin
    times = [0.5, 1.0]
    resolve(moment, time) = CalvanaPlots._resolve_moment(moment, time, times)
    @test resolve(:peak, nothing) === :peak
    @test resolve(nothing, 0.9) == 2
    @test_throws "give a moment or a time to read" resolve(nothing, nothing)
    @test_throws "not both" resolve(:peak, 0.9)
end
