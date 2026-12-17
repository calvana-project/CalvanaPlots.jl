# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using CalvanaPlots
using Test

# What a figure draws is computed in plain Julia values, and Makie is reached only from the
# files that draw, those in a subject's folder, and from the one file that turns the style
# into Makie's colours and Theme, so that the rest survives a change of plotting library.
# The package imports Makie's module name alone (`using Makie: Makie`), so every use of
# Makie is written `Makie.…`, and that prefix is what is searched for; prose that mentions
# Makie is not.

"""
    sources_using_makie(folder) -> Vector{String}

Return the paths, from the package's `src/`, of the Julia files under `src/folder` that use
a Makie name.
"""
function sources_using_makie(folder)
    src = joinpath(pkgdir(CalvanaPlots), "src")
    found = String[]
    for (dir, _, files) in walkdir(joinpath(src, folder)), file in files
        path = joinpath(dir, file)
        endswith(file, ".jl") &&
            occursin("Makie.", read(path, String)) &&
            push!(found, relpath(path, src))
    end
    return found
end

@testset "Makie is used only where a figure is drawn" begin
    @testset "no file under data/ uses Makie" begin
        @test isempty(sources_using_makie("data"))
    end
    @testset "under figures/, only a subject's files and the shared drawing use Makie" begin
        # A file in a subject's folder draws a figure, by a recipe or by combining others;
        # the shared folder holds plain values, but for the files drawing what several
        # subjects share: the style's plug, the key, the frame, and the colours of Tiles and
        # of plots linked. A file directly in figures/, or deeper in a subject, is neither.
        shared = [
            joinpath("figures", "common", "makie_style.jl"),
            joinpath("figures", "common", "makie_keys.jl"),
            joinpath("figures", "common", "makie_frame.jl"),
            joinpath("figures", "common", "makie_colors.jl"),
        ]
        in_subject(path) =
            (parts=splitpath(path); length(parts) == 3 && parts[2] != "common")
        @test all(
            path -> in_subject(path) || path in shared, sources_using_makie("figures")
        )
    end
    @testset "the style itself is plain values" begin
        src = joinpath(pkgdir(CalvanaPlots), "src")
        style = read(joinpath(src, "figures", "common", "style.jl"), String)
        @test !occursin("Makie.", style)
    end
end
