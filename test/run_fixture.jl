# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# A small run to draw over time, for the test files that need one, which include this file
# by name: a die of four Tiles under /CORE, in voltage domain VDD, beneath ambient air
# (Tile 5), run 3 ms in Steps of 0.5 ms from 318.15 K.

using CalvanaEngine:
    CalvanaEngine,
    align_power_models,
    build_power,
    build_run,
    build_thermal,
    build_workload,
    compile_chip,
    power_model_library,
    resolve_workload_streams
using CalvanaEngine.Power: CMOSActivity
using CalvanaEngine.Simulation: simulate!
using CalvanaEngine.Simulation: build_simulator, discretize
using CalvanaEngine.Workload: TraceData

const RUN_DESCRIPTION = CalvanaEngine.parse_config("""
    vocabulary:
      voltage_domains: [VDD]
      clock_domains: [CLK]
      power_models: [default]
      activities: [COMPUTE]
    materials:
      silicon: {conductivity: 150, density: 2330, specific_heat: 700}
      air: {conductivity: 1000, density: .inf, specific_heat: .inf}
    stack:
      - {layer: DIE, material: silicon, thickness: 0.7, datum: true}
      - {layer: AMBIENT, material: air, thickness: 1, on: DIE}
    clock_domains: {CLK: {nominal: 2.0e9, matching: "**"}}
    tree:
      - {block: CORE, voltage_domain: VDD, power_model: default, activity: COMPUTE}
    """)

const RUN_FLOORPLAN = CalvanaEngine.parse_floorplan("""
    floorplan:
      - {layer: AMBIENT, extent: [0, 0, 10, 10]}
      - layer: DIE
        extent: [0, 0, 10, 10]
        contains: [{path: /CORE, footprint: [0, 0, 10, 10], subdivision: grid_2x2}]
    """)

"""
    small_run(; busy_last=false) -> @NamedTuple{run, catalog, chip}

Return the run described above, simulated for 3 ms, its chip's catalog, and the chip: busy
for 2 ms and then quiet, or, with `busy_last`, quiet for 1.5 ms and then busy, so that its
last *Step* draws the most power.
"""
function small_run(; busy_last=false)
    (; chip, catalog) = compile_chip(RUN_DESCRIPTION, RUN_FLOORPLAN)
    models = align_power_models(catalog, power_model_library())
    busy, quiet = CMOSActivity(1e-9, 0.0, 0.0), CMOSActivity(1e-10, 0.0, 0.1)
    phases = busy_last ? [0.0015 => quiet, 0.002 => busy] : [0.002 => busy, 0.0015 => quiet]
    trace = TraceData([phases]; idle=quiet)
    streams = resolve_workload_streams(catalog, [trace => [:COMPUTE]])
    chip_power = build_power(chip, models)
    discrete = discretize(build_thermal(chip), chip_power, 5e-4)
    sim = build_simulator(discrete, chip_power, build_workload(chip, models, streams))
    run = build_run(sim, catalog; initial_temperature=318.15, V=0.8)
    simulate!(run, 0.003; F=(CLK=2e9,))
    return (; run, catalog, chip)
end

const TWO_NODE_DESCRIPTION = CalvanaEngine.parse_config("""
    vocabulary:
      voltage_domains: [VDD]
      clock_domains: [CLK]
      power_models: [default]
      activities: [COMPUTE]
    materials:
      silicon: {conductivity: 150, density: 2330, specific_heat: 700}
      air: {conductivity: 1000, density: .inf, specific_heat: .inf}
    stack:
      - {layer: DIE, material: silicon, thickness: 0.7, datum: true}
      - {layer: AMBIENT, material: air, thickness: 1, on: DIE}
    clock_domains: {CLK: {nominal: 2.0e9, matching: "**"}}
    tree:
      - chiplet: SOC
        voltage_domain: VDD
        power_model: default
        activity: COMPUTE
        contains: [{block: CORE}, {block: CACHE}]
    """)

const TWO_NODE_FLOORPLAN = CalvanaEngine.parse_floorplan("""
    floorplan:
      - {layer: AMBIENT, extent: [0, 0, 10, 10]}
      - layer: DIE
        extent: [0, 0, 10, 10]
        contains:
          - {path: /SOC/CORE, footprint: [0, 0, 5, 10], subdivision: grid_2x2}
          - {path: /SOC/CACHE, footprint: [5, 0, 10, 10], subdivision: grid_2x2}
    """)

"""
    two_node_run() -> @NamedTuple{run, catalog, chip}

Return a run of a chip of two *Nodes* under `/SOC`, `/SOC/CORE` on *Tiles* 1 to 4 and
`/SOC/CACHE` on *Tiles* 5 to 8, simulated for 3 ms, its catalog, and the chip.
"""
function two_node_run()
    (; chip, catalog) = compile_chip(TWO_NODE_DESCRIPTION, TWO_NODE_FLOORPLAN)
    models = align_power_models(catalog, power_model_library())
    busy, quiet = CMOSActivity(1e-9, 0.0, 0.0), CMOSActivity(1e-10, 0.0, 0.1)
    trace = TraceData([[0.002 => busy, 0.0015 => quiet]]; idle=quiet)
    streams = resolve_workload_streams(catalog, [trace => [:COMPUTE]])
    chip_power = build_power(chip, models)
    discrete = discretize(build_thermal(chip), chip_power, 5e-4)
    sim = build_simulator(discrete, chip_power, build_workload(chip, models, streams))
    run = build_run(sim, catalog; initial_temperature=318.15, V=0.8)
    simulate!(run, 0.003; F=(CLK=2e9,))
    return (; run, catalog, chip)
end
