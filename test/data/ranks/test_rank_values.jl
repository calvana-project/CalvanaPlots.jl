# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

include(joinpath(@__DIR__, "..", "..", "run_fixture.jl"))

@testset "a dot a run does not give is refused" begin
    @test_throws "not :median" CalvanaPlots._check_dots(
        [:peak, :median], CalvanaPlots.TEMPERATURE
    )
    @test_throws "does not add up" CalvanaPlots._check_dots(
        [:total_peak], CalvanaPlots.TEMPERATURE
    )
    @test CalvanaPlots._check_dots(
        [:peak, :trough, :average, :last, :total_peak], CalvanaPlots.POWER
    ) === nothing
end

@testset "limits matched by name or path, exact before pattern, longer before shorter" begin
    limits = Dict(
        "/SOC/*" => (peak=90,), "/SOC/CORE" => (peak=80,), "/SOC/C*" => (peak=85,)
    )
    found = CalvanaPlots._row_limits(
        limits, ["CORE", "CACHE", "IO"], ["/SOC/CORE", "/SOC/CACHE", "/SOC/IO"], [:peak]
    )
    @test found == reshape([80.0, 85.0, 90.0], 3, 1)
    @testset "a dot with no limit, and no limits at all" begin
        found = CalvanaPlots._row_limits(
            Dict("GPU" => (peak=95,)), ["GPU"], ["GPU"], [:average, :peak]
        )
        @test isequal(found, [NaN 95.0])
        @test all(isnan, CalvanaPlots._row_limits(nothing, ["GPU"], ["GPU"], [:peak]))
    end
    @testset "a key naming no row is warned about" begin
        @test_logs (:warn, r"\"/GPPU\"") CalvanaPlots._row_limits(
            Dict("/GPPU" => (peak=95,)), ["GPU"], ["/GPU"], [:peak]
        )
    end
    @testset "limits that are not a Dict are refused" begin
        @test_throws "expected a Dict" CalvanaPlots._row_limits(
            95, ["GPU"], ["GPU"], [:peak]
        )
    end
    @testset "a key that is not a name is refused" begin
        @test_throws "a limit's key is 1" CalvanaPlots._row_limits(
            Dict(1 => (peak=95,)), ["GPU"], ["GPU"], [:peak]
        )
    end
    @testset "a limit that is not limits by dot is refused" begin
        @test_throws "expected limits by dot" CalvanaPlots._row_limits(
            Dict("GPU" => 95), ["GPU"], ["GPU"], [:peak]
        )
        @testset "also under a key that names no row" begin
            @test_throws "expected limits by dot" CalvanaPlots._row_limits(
                Dict("zzz" => 95), ["GPU"], ["GPU"], [:peak]
            )
        end
    end
    @testset "a limit that is not a number is refused, naming its key and dot" begin
        for limit in ("95", nothing, missing)
            @test_throws "the limit of \"GPU\" on :peak" CalvanaPlots._row_limits(
                Dict("GPU" => (peak=limit,)), ["GPU"], ["GPU"], [:peak]
            )
        end
    end
    @testset "two patterns of one length: the first by its text, the other not warned" begin
        limits = Dict("/A*" => (peak=1.0,), "/*B" => (peak=2.0,))
        found = @test_logs CalvanaPlots._row_limits(limits, ["AB"], ["/AB"], [:peak])
        @test found == [2.0;;]  # "/*B" sorts before "/A*"
        @test CalvanaPlots._limit_keys(limits) == ["/*B", "/A*"]
    end
    @testset "a key by a row's bare name, its path differing" begin
        found = CalvanaPlots._row_limits(
            Dict("CORE" => (peak=80,)), ["CORE"], ["/SOC/CORE"], [:peak]
        )
        @test found == [80.0;;]
    end
    @testset "a limit on a dot the ranking lacks is warned about" begin
        @test_logs (:warn, r":peek") CalvanaPlots._row_limits(
            Dict("GPU" => (peek=95,)), ["GPU"], ["GPU"], [:peak]
        )
    end
    @testset "a limit is warned about once, however many rows its key names" begin
        @test_logs (:warn, r":peek") CalvanaPlots._row_limits(
            Dict("HBM*" => (peek=95,)), ["HBM0", "HBM1"], ["HBM0", "HBM1"], [:peak]
        )
    end
    @testset "a pattern's other characters are literal" begin
        @test CalvanaPlots._name_matches("/A.B*", "/A.B0")
        @test !CalvanaPlots._name_matches("/A.B*", "/AxB0")
    end
end

@testset "a row's margin is its tightest dot against its own limit" begin
    values = [71.0 92.0; 80.5 84.0; 48.0 55.0]
    limits = [85.0 95.0; 82.0 85.0; NaN NaN]
    dots = [:average, :peak]
    @test CalvanaPlots._row_margins(values, limits, dots, :higher) == [3.0, 1.0, Inf]
    @test CalvanaPlots._row_margins([5.0;;], [2.0;;], [:average], :lower) == [3.0]
    @testset "a dot with no value takes no part" begin
        @test CalvanaPlots._row_margins([NaN 100.0], [90.0 90.0], dots, :higher) == [-10.0]
    end
    @testset "no worse way: the room below the limit, as for higher" begin
        @test CalvanaPlots._row_margins([5.0;;], [8.0;;], [:last], :none) == [3.0]
    end
end

@testset "a peak's limit is a ceiling and a trough's a floor, whatever the quantity" begin
    side(dot, worse) = CalvanaPlots._limit_side(dot, worse)
    @test side(:peak, :higher) === side(:peak, :lower) === side(:peak, :none) === :higher
    @test side(:trough, :higher) ===
        side(:trough, :lower) ===
        side(:trough, :none) ===
        :lower
    @test side(:average, :lower) === side(:last, :lower) === :lower
    @test side(:average, :higher) === side(:p95, :none) === :higher
    # A margin, worse lower, with a ceiling of 20 on its peak and a floor of 5 under its
    # trough: 12 is 8 under the ceiling, 3 is 2 below the floor.
    @test CalvanaPlots._row_margins([12.0 3.0], [20.0 5.0], [:peak, :trough], :lower) ==
        [-2.0]
end

@testset "the rows' order, top first" begin
    values = [71.0 92.0; 80.5 84.0; 48.0 55.0]
    margins = [3.0, 1.0, Inf]
    order(sort, worse=:higher) =
        CalvanaPlots._rank_order(values, margins, [:average, :peak], sort, worse)
    @test order(:margin) == [2, 1, 3]
    @test order(:peak) == [1, 2, 3]
    @test order(:average) == [2, 1, 3]
    @test order(:peak, :lower) == [3, 2, 1]
    @test order(:given) == [1, 2, 3]
    @test_throws "sort is :median" order(:median)
    @test_throws "sort is \"peak\"" order("peak")
    @testset "a row with no value goes last" begin
        @test CalvanaPlots._rank_order(
            [NaN; 5.0; 9.0;;], [Inf, Inf, Inf], [:peak], :peak, :higher
        ) == [3, 2, 1]
    end
    @testset "the default order" begin
        @test CalvanaPlots._default_sort(Dict(), [:peak], :higher) === :margin
        @test CalvanaPlots._default_sort(nothing, [:average, :peak], :higher) === :peak
        @test CalvanaPlots._default_sort(nothing, [:average], :higher) === :average
        @test CalvanaPlots._default_sort(nothing, [:peak], :none) === :given
    end
end

@testset "a run's groups give their dots from their lines" begin
    (; run) = two_node_run()
    ranks = CalvanaPlots._run_rank_values(
        run, nothing, CalvanaPlots.TEMPERATURE, nothing, [:average, :peak]
    )
    @test ranks.names == ["CORE", "CACHE"] && ranks.paths == ["/SOC/CORE", "/SOC/CACHE"]
    lines = CalvanaPlots._run_group_series(
        run,
        CalvanaPlots._run_groups(run, nothing).members,
        CalvanaPlots.TEMPERATURE,
        maximum,
        false,
    ).values
    @testset "over the run's Steps, its start left out" begin
        steps = lines[:, 2:end]
        @test ranks.values[:, 2] == vec(maximum(steps; dims=2))
        @test ranks.values[:, 1] ≈ vec(sum(steps; dims=2)) ./ size(steps, 2)
    end
    @testset "a power, which has no start, over every Step" begin
        power = CalvanaPlots.POWER
        ranked = CalvanaPlots._run_rank_values(
            run, nothing, power, nothing, [:peak, :average]
        )
        power_lines = CalvanaPlots._run_group_series(
            run,
            CalvanaPlots._run_groups(run, nothing).members,
            power,
            CalvanaPlots._default_reduction(power),
            false,
        ).values
        @test ranked.values[:, 1] == vec(maximum(power_lines; dims=2))
        @test ranked.values[:, 2] ≈ vec(sum(power_lines; dims=2)) ./ size(power_lines, 2)
        @testset "the trough, and every group at the Step of their largest total" begin
            more = CalvanaPlots._run_rank_values(
                run, nothing, power, nothing, [:trough, :total_peak]
            )
            @test more.values[:, 1] == vec(minimum(power_lines; dims=2))
            busiest = argmax(vec(sum(power_lines; dims=1)))
            @test more.values[:, 2] == power_lines[:, busiest]
        end
    end
end

@testset "a tornado's rows, the widest gap first" begin
    @test CalvanaPlots._gap_order([95.0, 84.0, 85.0], [79.0, 89.0, 87.0]) == [1, 2, 3]
    @test CalvanaPlots._gap_order([1.0, 1.0, 1.0], [2.0, 9.0, 4.0]) == [2, 3, 1]
    @testset "an infinite gap goes last" begin
        @test CalvanaPlots._gap_order([Inf, 1.0, 2.0], [3.0, 4.0, 5.0]) == [2, 3, 1]
    end
    @testset "unsigned answers do not wrap around" begin
        @test CalvanaPlots._gap_order(UInt8[5, 1, 2], UInt8[3, 4, 2]) == [2, 1, 3]
    end
    @testset "a gap that is not finite goes last, equal gaps keep their order" begin
        @test CalvanaPlots._gap_order([NaN, 1.0, 1.0, 0.0], [5.0, 3.0, 3.0, 9.0]) ==
            [4, 2, 3, 1]
    end
end
