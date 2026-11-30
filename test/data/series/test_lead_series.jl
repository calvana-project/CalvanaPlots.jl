# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

@testset "the lead: the worst block's distance from the median of all" begin
    values = [92.0 80.0; 75.0 95.0; 71.0 70.0]  # three blocks, two times
    higher = CalvanaPlots._lead_series(values, :higher)
    @test higher.lead == [17.0, 15.0]
    @test higher.leader == [1, 2]
    @testset "lower is worse: the lowest, below the median" begin
        lower = CalvanaPlots._lead_series(values, :lower)
        @test lower.lead == [4.0, 10.0] && lower.leader == [3, 3]
    end
    @testset "no worse way: the farthest from the median, either way" begin
        either = CalvanaPlots._lead_series([0.0; 10.0; 3.0;;], :none)
        @test either.lead == [7.0] && either.leader == [2]
        below = CalvanaPlots._lead_series([0.0; 9.0; 10.0;;], :none)
        @test below.lead == [9.0] && below.leader == [1]
    end
    @testset "two blocks lead by half their difference" begin
        @test CalvanaPlots._lead_series([92.0; 72.0;;], :higher).lead == [10.0]
    end
    @testset "fewer than two values: no lead, no leader" begin
        gap = CalvanaPlots._lead_series([1.0 NaN; 2.0 3.0], :higher)
        @test gap.leader == [2, 0] && isnan(gap.lead[2])
    end
end

@testset "one row per leader, joined where the lead changes hands" begin
    rows = CalvanaPlots._leader_rows([17.0, 16.0, 15.0], [1, 1, 3])
    @test rows.blocks == [1, 3]
    @test isequal(rows.values, [17.0 16.0 15.0; NaN NaN 15.0])
end

@testset "a lead is a difference: no offset, a temperature's in K" begin
    lead = CalvanaPlots._lead_quantity(CalvanaPlots.TEMPERATURE)
    @test (lead.label, lead.unit, lead.scale, lead.offset) == ("Lead", "K", 1.0, 0.0)
    @test CalvanaPlots._lead_quantity(CalvanaPlots.POWER).unit == "W"
    @test CalvanaPlots._lead_quantity(nothing) === nothing
end
