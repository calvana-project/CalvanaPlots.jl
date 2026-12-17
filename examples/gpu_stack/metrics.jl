# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# Illustrative metrics for the accelerator in this folder: made up, not simulated, and
# the same at every run. They give the viewer something to colour until a run of the
# engine does.

using CalvanaEngine.Catalog: leafpath
using CalvanaEngine.Compile: nstates, ntiles, region
using CalvanaEngine.Geometry: shapes

"""
    gpu_stack_metrics(chip, catalog) -> @NamedTuple{temperature, power}

Return an illustrative temperature, in K as the engine gives it, and power, in W, for each
*Tile* of the accelerator in `chip.yaml` and `floorplan.yaml`: in the engine's units, so a
figure takes them with `units=:engine`. The die runs two hot spots over its compute blocks,
which fade through the spreader and the sink, and the air holds 25 °C. Power is spread over
each block by area, the compute blocks drawing most; a *Tile* whose *Leaf* draws none, or
that has no *Leaf*, such as one of the heatsink's, has no power value, `NaN`, and is drawn
grey.
"""
function gpu_stack_metrics(chip, catalog)
    # Power density, in W/mm², of each block, by the block's name in the Leaf's path.
    density = Dict("SM0" => 0.9, "SM1" => 0.8, "HBM" => 0.3, "IO" => 0.15, "DMA" => 0.2)
    temperature = Float64[]
    power = Float64[]
    for tile in 1:ntiles(chip)
        rect = only(shapes(region(chip, tile)))
        x, y = (rect.west + rect.east) / 2, (rect.south + rect.north) / 2
        leaf = leafpath(catalog, tile)
        if tile > nstates(chip)  # the air, held at a fixed temperature
            push!(temperature, 298.15)
            push!(power, NaN)
            continue
        end
        # The die is where the Leaves are; the spreader and the sink above it run cooler.
        fade = leaf === nothing ? 2.5 : 1.0
        spots =
            50 * exp(-((x - 10)^2 + (y - 5)^2) / 30) +
            30 * exp(-((x - 20)^2 + (y - 5)^2) / 20)
        push!(temperature, 318.15 + spots / fade)  # 45 °C, and the spots above it
        block = leaf === nothing ? nothing : split(string(leaf), '/')[3]
        area = (rect.east - rect.west) * (rect.north - rect.south)
        push!(power, block === nothing ? NaN : density[block] * area)
    end
    return (; temperature, power)
end
