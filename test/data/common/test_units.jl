# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

@testset "a unit is picked so the largest value reads from 1 to 1000" begin
    @test CalvanaPlots._si_unit(0.0025, "s") == (unit="ms", factor=1e-3)
    @test CalvanaPlots._si_unit(2.5e-7, "m") == (unit="nm", factor=1e-9)
    @test CalvanaPlots._si_unit(1500.0, "W") == (unit="kW", factor=1e3)
    @test CalvanaPlots._si_unit(-0.004, "W") == (unit="mW", factor=1e-3)  # by magnitude
    @testset "beyond the prefixes, the nearest; zero or no number, the base unit" begin
        @test CalvanaPlots._si_unit(1e-12, "s").unit == "ns"
        @test CalvanaPlots._si_unit(1e7, "W").unit == "kW"
        @test CalvanaPlots._si_unit(0.0, "s") == (unit="s", factor=1.0)
        @test CalvanaPlots._si_unit(Inf, "s") == (unit="s", factor=1.0)
    end
    @testset "for the value as its digits write it, where they are given" begin
        # 999.7 mW at two significant digits is written 1000: it takes W, and is 1 W.
        @test CalvanaPlots._si_unit(0.9997, "W"; digits=(; sigdigits=2)) ==
            (unit="W", factor=1.0)
        @test CalvanaPlots._si_unit(0.9997, "W") == (unit="mW", factor=1e-3)
        @test CalvanaPlots._si_unit(0.9994, "W"; digits=(; sigdigits=4)).unit == "mW"
        @test CalvanaPlots._si_unit(9.9996e-4, "W"; digits=(; digits=1)).unit == "mW"
    end
end

@testset "time reads in SI units below a minute, then in minutes and hours" begin
    @test CalvanaPlots._time_unit(0.003).unit == "ms"
    @test CalvanaPlots._time_unit(59.0).unit == "s"
    @test CalvanaPlots._time_unit(60.0) == (unit="min", factor=60.0)
    @test CalvanaPlots._time_unit(7200.0) == (unit="h", factor=3600.0)
    @testset "each unit from its own one: 1 s is s, 1 ms is ms, an hour is h" begin
        @test CalvanaPlots._time_unit(1.0).unit == "s"
        @test CalvanaPlots._si_unit(1e-3, "s").unit == "ms"
        @test CalvanaPlots._time_unit(3600.0) == (unit="h", factor=3600.0)
    end
end

@testset "a time unit named, or refused listing those known" begin
    @test CalvanaPlots._named_time_unit("min") == (unit="min", factor=60.0)
    @test CalvanaPlots._named_time_unit("µs") == (unit="µs", factor=1e-6)
    @test CalvanaPlots._named_time_unit("ns") == (unit="ns", factor=1e-9)
    message = "no time unit named \"days\"; expected one of \"ns\""
    @test_throws message CalvanaPlots._named_time_unit("days")
    @testset "\"us\" is a name for µs, and the refusal says so" begin
        @test CalvanaPlots._named_time_unit("us") == (unit="µs", factor=1e-6)
        @test_throws "or \"us\" for \"µs\"" CalvanaPlots._named_time_unit("days")
    end
end

@testset "a time unit given as a name, picked where none is, or refused" begin
    @test CalvanaPlots._shown_time_unit("ms", [1.0]) == (unit="ms", factor=1e-3)
    @test CalvanaPlots._shown_time_unit(nothing, [0.002]).unit == "ms"
    message = "time_unit is :ms; expected a name such as \"ms\""
    @test_throws message CalvanaPlots._shown_time_unit(:ms, [1.0])
end

@testset "a time axis is titled with its unit" begin
    @test CalvanaPlots._time_label("ms") == "Time (ms)"
end
