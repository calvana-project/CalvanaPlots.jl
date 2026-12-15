# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# A chip for the section's tests, which include this file by name: a board below the Datum,
# a die of two blocks, a paste between the die and a sink cut 2 by 2, and ambient air above
# with a film under it.

using CalvanaEngine: compile_chip, parse_config, parse_floorplan

const SECTION_DESCRIPTION = parse_config("""
    vocabulary: {voltage_domains: [VDD], clock_domains: [CLK], power_models: [default]}
    materials:
      silicon: {conductivity: 150, density: 2330, specific_heat: 700}
      copper: {conductivity: 400, density: 8960, specific_heat: 385}
      paste: {conductivity: 4, density: 2000, specific_heat: 800}
      film: {conductivity: 3, density: 1, specific_heat: 1}
      air: {conductivity: 1000, density: .inf, specific_heat: .inf}
    stack:
      - {layer: BOARD, material: copper, thickness: 2, below: DIE}
      - {layer: DIE, material: silicon, thickness: 0.15, datum: true}
      - layer: SINK
        material: copper
        thickness: 6.9
        on: DIE
        interface: [{face: bottom, material: paste, thickness: 0.02}]
      - layer: AMBIENT
        material: air
        thickness: 1
        on: SINK
        interface: [{face: bottom, material: film, thickness: 1.0}]
    voltage_domains: {VDD: "**"}
    clock_domains: {CLK: "**"}
    power_models: {default: "**"}
    tree:
      - socket: S0
        contains: [{block: CORE_0}, {block: CORE_1}]
    """)

const SECTION_FLOORPLAN = parse_floorplan("""
    floorplan:
      - {layer: AMBIENT, extent: [0, 0, 20, 10]}
      - {layer: SINK, extent: [0, 0, 20, 10], subdivision: grid_2x2}
      - {layer: BOARD, extent: [0, 0, 20, 10]}
      - layer: DIE
        extent: [0, 0, 20, 10]
        contains:
          - {path: /S0/CORE_0, footprint: [0, 0, 5, 10]}
          - {path: /S0/CORE_1, footprint: [5, 0, 20, 10]}
    """)

const SECTION_CHIP = compile_chip(SECTION_DESCRIPTION, SECTION_FLOORPLAN)
