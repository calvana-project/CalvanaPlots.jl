# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The examples run in a window, which a test cannot open; what they build is checked here,
# so that an example breaks a test rather than a reader's first run.

using CalvanaEngine: compile_chip, load_config, load_floorplan
using CalvanaEngine.Catalog: leafpath
using CalvanaEngine.Compile: nstates, ntiles

include(joinpath(@__DIR__, "..", "examples", "gpu_stack", "metrics.jl"))

"""
    example_call(file, name::Symbol) -> Expr

Return the one call to the function `name` that the example `file` assigns from, as it is
written there, so that a test runs what the example runs.
"""
function example_call(file, name::Symbol)
    toplevel = Meta.parseall(read(file, String)).args
    assigned = [expr.args[2] for expr in toplevel if Meta.isexpr(expr, :(=))]
    return only(
        call for call in assigned if Meta.isexpr(call, :call) && call.args[1] === name
    )
end

@testset "the gpu_stack example" begin
    folder = joinpath(@__DIR__, "..", "examples", "gpu_stack")
    (; chip, catalog) = compile_chip(
        load_config(joinpath(folder, "chip.yaml")),
        load_floorplan(joinpath(folder, "floorplan.yaml")),
    )
    metrics = gpu_stack_metrics(chip, catalog)

    @testset "compiles to a die of some hundreds of Tiles under its spreader and sink" begin
        names = [layer.name for layer in stack_geometry(chip, catalog)]
        @test names == [:DIE, :SPREADER, :SINK, :AMBIENT]
        @test ntiles(chip) > 500
    end
    @testset "power only where a Leaf draws it, none elsewhere" begin
        has_leaf = [leafpath(catalog, tile) !== nothing for tile in 1:ntiles(chip)]
        @test all(isfinite, metrics.power[has_leaf])
        @test all(isnan, metrics.power[.!has_leaf])
    end
    @testset "opens in the viewer in K, every temperature inside the bar's range" begin
        # The metrics are in K, and the viewer read them as °C, its default: every Tile of
        # the die past the top of the bar, and a hover of 330.47 °C. The viewer is opened
        # by the call examples/chipviewer.jl makes, read from the file.
        example = joinpath(@__DIR__, "..", "examples", "chipviewer.jl")
        call = example_call(example, :chipviewer)
        opened = :(
            let chip = $chip, catalog = $catalog, metrics = $metrics
                $call
            end
        )
        (; figure, plot) = Core.eval(@__MODULE__, opened)
        @test length(meshes(plot)) == 4
        bar = only(filter(block -> block isa Makie.Colorbar, figure.content))
        @test bar.label[] == "Temperature (K)"
        # The bar holds its range in single precision.
        @test all(isapprox.(Tuple(bar.limits[]), (273.15, 393.15); atol=1e-4))
        @test all(value -> 273.15 < value < 393.15, metrics.temperature)
        hover = first(meshes(plot)).inspector_label[](nothing, 1, nothing)
        @test hover == "Tile 1, DIE\n/GPU/SM0/U1_1\nTemperature 330.47 K"
    end
end
