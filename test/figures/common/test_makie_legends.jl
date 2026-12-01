# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using Makie: Makie

@testset "a figure dropped is freed with its legend" begin
    draw() = (timeplot([1.0, 2.0], [1.0 2.0; 3.0 4.0]); nothing)
    draw()
    GC.gc(true)
    before = length(CalvanaPlots._LEGENDS)
    foreach(_ -> draw(), 1:5)
    GC.gc(true)
    GC.gc(true)
    @test length(CalvanaPlots._LEGENDS) <= before
end

@testset "a legend replaced leaves one in its cell" begin
    figure, axis, plot = timeplot([1.0, 2.0], [1.0 2.0])
    timeplot!(axis, [1.0, 2.0], [3.0 4.0])
    @test count(block -> block isa Makie.Legend, figure.content) == 1
    CalvanaPlots._set_legend!(axis, Makie.LineElement[], String[])
    @test count(block -> block isa Makie.Legend, figure.content) == 0
    @test CalvanaPlots._legend_of(axis) === nothing
end
