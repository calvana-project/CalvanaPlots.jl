# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# A small chip whose links are known, for the test files that need one, which include this
# file by name: four Activities, ACCEL run by no Leaf; CORE_0 runs COMPUTE, CORE_1 COMPUTE
# and IO, L2 IO and MEMORY, and GPU none; CORE_0 and CORE_1 in voltage domain VDD, L2 and
# GPU in VDD_IO.

using CalvanaEngine: CalvanaEngine, compile_chip

"""
    links_chip() -> @NamedTuple{chip, catalog}

Return the chip described above, compiled, and its catalog. Compiling it warns that ACCEL
is run by no *Leaf*.
"""
function links_chip()
    description = CalvanaEngine.parse_config("""
        vocabulary:
          voltage_domains: [VDD, VDD_IO]
          clock_domains: [CLK]
          power_models: [default]
          activities: [COMPUTE, IO, MEMORY, ACCEL]
        materials:
          silicon: {conductivity: 150, density: 2330, specific_heat: 700}
          air: {conductivity: 1000, density: .inf, specific_heat: .inf}
        stack:
          - {layer: DIE, material: silicon, thickness: 0.7, datum: true}
          - {layer: AMBIENT, material: air, thickness: 1, on: DIE}
        voltage_domains:
          VDD: {nominal: 0.8, matching: "/CORE_*"}
          VDD_IO: {nominal: 1.0, matching: ["/L2", "/GPU"]}
        clock_domains: {CLK: {nominal: 2.0e9, matching: "**"}}
        power_models: {default: "**"}
        tree:
          - {block: CORE_0, activity: COMPUTE}
          - {block: CORE_1, activity: [COMPUTE, IO]}
          - {block: L2, activity: [IO, MEMORY]}
          - {block: GPU}
        """)
    floorplan = CalvanaEngine.parse_floorplan("""
        floorplan:
          - {layer: AMBIENT, extent: [0, 0, 40, 10]}
          - layer: DIE
            extent: [0, 0, 40, 10]
            contains:
              - {path: /CORE_0, footprint: [0, 0, 10, 10]}
              - {path: /CORE_1, footprint: [10, 0, 20, 10], subdivision: grid_2x2}
              - {path: /L2, footprint: [20, 0, 30, 10]}
              - {path: /GPU, footprint: [30, 0, 40, 10]}
        """)
    (; chip, catalog) = @test_logs (:warn, r"ACCEL") match_mode = :any compile_chip(
        description, floorplan
    )
    return (; chip, catalog)
end
