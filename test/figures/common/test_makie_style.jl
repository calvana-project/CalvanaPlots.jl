# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using Makie: Makie

@testset "the groups take Wong's colours, then Glasbey's" begin
    colors = CalvanaPlots._group_colors()
    @test colors[1:7] == Makie.to_color.(Makie.wong_colors())
    @test colors[8] == first(Makie.to_colormap(:glasbey_bw_n256))
    @testset "the first colours are all different" begin
        @test allunique(colors[1:20])
    end
end

@testset "the Theme gives Makie's own plots the style's look" begin
    theme = CalvanaPlots.calvana_theme()
    @test Makie.to_value(theme.palette.color) == CalvanaPlots._group_colors()
    @test Makie.to_value(theme.Lines.linewidth) == CalvanaPlots._STYLE.line_width
    @test Makie.to_value(theme.Scatter.markersize) == CalvanaPlots._STYLE.markersize
end

@testset "loading CalvanaPlots leaves Makie's theme as it was" begin
    @test !haskey(Makie.current_default_theme(), :calvana)
    @test Makie.to_value(Makie.current_default_theme().palette.color) !=
        CalvanaPlots._group_colors()
end
