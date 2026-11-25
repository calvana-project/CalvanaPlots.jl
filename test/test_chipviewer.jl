# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using CalvanaEngine: compile_chip, parse_config, parse_floorplan

@testset "chipviewer" begin
    description = parse_config(
        """
vocabulary: {voltage_domains: [VDD, VMEM], clock_domains: [CLK], power_models: [default]}
materials:
  silicon: {conductivity: 150, density: 2330, specific_heat: 700}
  air: {conductivity: 1000, density: .inf, specific_heat: .inf}
stack:
  - {layer: DIE, material: silicon, thickness: 0.7, datum: true}
  - {layer: AMBIENT, material: air, thickness: 1, on: DIE}
voltage_domains: {VDD: "/S0/CORE_0", VMEM: "/S0/CORE_1"}
clock_domains: {CLK: "**"}
power_models: {default: "**"}
tree:
  - socket: S0
    contains: [{block: CORE_0}, {block: CORE_1}]
"""
    )
    floorplan = parse_floorplan("""
        floorplan:
          - {layer: AMBIENT, extent: [0, 0, 20, 10]}
          - layer: DIE
            extent: [0, 0, 20, 10]
            contains:
              - {path: /S0/CORE_0, footprint: [1, 1, 5, 7]}
              - {path: /S0/CORE_1, footprint: [6, 1, 10, 7]}
        """)
    (; chip, catalog) = compile_chip(description, floorplan)
    (; figure, plot, controls) = chipviewer(
        chip, catalog; metrics=(temperature=[60.0, 90.0], power=[1.0, 2.0])
    )

    @testset "opens on the first metric, in its standard range" begin
        @test plot.quantity[] === :temperature
        @test controls.metric.selection[] == "temperature"
    end
    @testset "the metric menu recolours, and none leaves the Tiles plain" begin
        controls.metric.i_selected[] = 3  # power, which has no standard range
        @test plot.quantity[] === nothing
        controls.metric.i_selected[] = 1  # none
        @test all(isnan, Makie.to_value(plot.tile_values))
    end
    @testset "the air starts hidden, and each Layer has a toggle" begin
        @test plot.hidden[] == [:AMBIENT]
        controls.layers[1].active[] = false
        @test plot.hidden[] == [:DIE, :AMBIENT]
        controls.layers[1].active[] = true
    end
    @testset "the grouping menu groups by path level or by domain" begin
        controls.grouping.selection[] = "path level 2"
        @test plot.groups[][1:2] == [1, 2]
        @test plot.group_names[] == ["/S0/CORE_0", "/S0/CORE_1"]
        controls.grouping.selection[] = "voltage domain"
        @test plot.groups[][1:2] == [1, 2]
        @test startswith(plot.group_names[][2], "VMEM")
        controls.grouping.selection[] = "none"
        @test plot.groups[] === nothing
    end
    @testset "inverse view turns the stack upside down" begin
        controls.inverted.active[] = true
        @test plot.inverted[]
        controls.inverted.active[] = false
    end
    @testset "coupling lines join the die to the air, and can be hidden" begin
        @test isempty(plot.coupling_points[])  # the air is hidden
        controls.layers[2].active[] = true
        @test length(plot.coupling_points[]) == 2 * 2  # each core under the air
        controls.couplings.active[] = false
        @test !plot.show_couplings[]
        controls.layers[2].active[] = false
    end
    @testset "the inset slider is curved" begin
        Makie.set_close_to!(controls.inset, 0.5)
        @test plot.inset[] ≈ 0.25
    end
end
