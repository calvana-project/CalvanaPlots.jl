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
    @test Makie.to_value(theme.colormap) === CalvanaPlots._STYLE.other_quantity.colormap
    @test Makie.to_value(theme.nan_color) === CalvanaPlots._STYLE.no_value
    @test Makie.to_value(theme.Heatmap.nan_color) === CalvanaPlots._STYLE.no_value
end

@testset "a margin over its limit is red, and a difference hotter is red" begin
    reddish(color) = color.r > color.b
    low_end(quantity) = first(Makie.to_colormap(CalvanaPlots._look(quantity).colormap))
    high_end(quantity) = last(Makie.to_colormap(CalvanaPlots._look(quantity).colormap))
    @test reddish(low_end(CalvanaPlots.MARGIN)) && !reddish(high_end(CalvanaPlots.MARGIN))
    @test reddish(high_end(CalvanaPlots.TEMPERATURE_DIFFERENCE))
    @test !reddish(low_end(CalvanaPlots.TEMPERATURE_DIFFERENCE))
end

@testset "loading CalvanaPlots leaves Makie's theme as it was" begin
    @test Makie.to_value(Makie.current_default_theme().palette.color) !=
        CalvanaPlots._group_colors()
end
