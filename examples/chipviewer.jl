# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# Open the 3D viewer on an accelerator of realistic dimensions, in a GLMakie window.
#
#     julia --project=examples -e 'using Pkg; Pkg.instantiate()'   # the first time
#     julia --project=examples examples/chipviewer.jl
#
# The chip is described in gpu_stack/chip.yaml and gpu_stack/floorplan.yaml; its
# temperature and power are illustrative, from gpu_stack/metrics.jl, until a run of the
# engine gives real ones. They are in the engine's units, temperatures in K, so the
# viewer is opened with `units=:engine`; in the plot's units, its default, it would read
# them as °C.

using CalvanaEngine: compile_chip, load_config, load_floorplan
using CalvanaPlots
using GLMakie

include(joinpath(@__DIR__, "gpu_stack", "metrics.jl"))

folder = joinpath(@__DIR__, "gpu_stack")
(; chip, catalog) = compile_chip(
    load_config(joinpath(folder, "chip.yaml")),
    load_floorplan(joinpath(folder, "floorplan.yaml")),
)
metrics = gpu_stack_metrics(chip, catalog)
(; figure) = chipviewer(chip, catalog; metrics, units=:engine)
wait(display(figure))
