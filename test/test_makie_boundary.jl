# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using CalvanaPlots
using Test

# What a figure draws is computed in plain Julia values, and Makie is reached only from the
# files that draw, so that the rest survives a change of plotting library. The package
# imports Makie's module name alone (`using Makie: Makie`), so every use of Makie is written
# `Makie.…`, and that prefix is what is searched for; prose that mentions Makie is not.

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
    @testset "under figures/, only a file defining a recipe uses Makie" begin
        src = joinpath(pkgdir(CalvanaPlots), "src")
        defines_recipe(path) = occursin("Makie.@recipe", read(joinpath(src, path), String))
        @test isempty(filter(!defines_recipe, sources_using_makie("figures")))
    end
end
