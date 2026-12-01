# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# A line's value at the end of each of n Steps of one second, from 0.
steps(line) = 0:length(line)
function excursions(line, limit, gate, band, worse=:higher; conventions...)
    return CalvanaPlots._excursions(
        steps(line), line, limit, gate, band, worse; conventions...
    )
end

@testset "a line wobbling at its limit makes one excursion, not one per wobble" begin
    wobbling = [80, 96, 94.5, 95.5, 94.8, 96, 80]
    found = excursions(wobbling, 95, 3, 10)
    @test (found.start, found.stop) == ([1.0], [6.0])
    @testset "the time over leaves the dips within the gate out" begin
        @test found.time_over == 3.0
    end
    @testset "one per real excursion, re-armed once back a gate inside" begin
        twice = [80, 96, 91, 96, 80]
        @test length(excursions(twice, 95, 3, 10).start) == 2
        @test length(excursions([80, 96, 93, 96, 80], 95, 3, 10).start) == 1
    end
end

@testset "the rise, from standing a band inside the limit to the crossing" begin
    # The third crossing re-armed at 90, never standing 10 K inside: no rise for it.
    line = [80, 88, 96, 80, 96, 90, 96]
    found = excursions(line, 95, 3, 10)
    @test isequal(found.rise, [2.0, 1.0, NaN])
    @testset "worse lower crosses downwards" begin
        cooling = excursions([20, 12, 4, 20], 5, 3, 10, :lower)
        @test (cooling.start, cooling.stop, cooling.rise) == ([2.0], [3.0], [2.0])
    end
end

@testset "the conventions at the run's edges and at the limit" begin
    @testset "strict: at the limit is not over, unless asked" begin
        @test isempty(excursions([80, 95, 80], 95, 3, 10).start)
        @test length(excursions([80, 95, 80], 95, 3, 10; strict=false).start) == 1
    end
    @testset "armed at the start: a line starting just inside has its crossing counted" begin
        @test length(excursions([94, 96, 80], 95, 3, 10).start) == 1
        @test isempty(excursions([94, 96, 80], 95, 3, 10; armed_at_start=false).start)
    end
    @testset "a line over from the start is an excursion from the start" begin
        found = excursions([97, 96, 80], 95, 3, 10)
        @test (found.start, found.stop) == ([0.0], [2.0])
        @test isnan(only(found.rise))
        @test isempty(excursions([97, 96, 80], 95, 3, 10; count_start_over=false).start)
    end
    @testset "an excursion open at the end is counted up to the end" begin
        found = excursions([80, 96, 97], 95, 3, 10)
        @test (found.start, found.stop) == ([1.0], [3.0])
        unclosed = excursions([80, 96, 97], 95, 3, 10; count_open_end=false)
        @test isempty(unclosed.start) && isempty(unclosed.rise)
        @test unclosed.time_over == 2.0
    end
    @test CalvanaPlots._EXCURSION_CONVENTIONS ==
        (; strict=true, armed_at_start=true, count_start_over=true, count_open_end=true)
end

@testset "a value that is not finite is skipped" begin
    found = excursions([80, NaN, 96, 80], 95, 3, 10)
    @test (found.start, found.stop, found.time_over) == ([2.0], [3.0], 1.0)
end

@testset "edges of the wrong length are refused" begin
    @test_throws DimensionMismatch CalvanaPlots._excursions(
        0:2, [80, 96, 80], 95, 3, 10, :higher
    )
end
