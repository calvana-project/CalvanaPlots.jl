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
    @testset "refuses a metric named none, or of the wrong length, when it opens" begin
        @test_throws ArgumentError chipviewer(chip, catalog; metrics=(none=[1.0, 2.0],))
        @test_throws DimensionMismatch chipviewer(
            chip, catalog; metrics=(temperature=[1.0, 2.0], power=[1.0])
        )
    end
    (; figure, scene, plot, controls) = chipviewer(
        chip,
        catalog;
        metrics=(temperature=[60.0, 90.0], activity=[1.0, 2.0], power=[1.0, 2.0]),
    )

    colorbar = only(filter(block -> block isa Makie.Colorbar, figure.content))
    @testset "opens on the first metric, as its standard quantity" begin
        @test plot.quantity[] === CalvanaPlots.TEMPERATURE
        @test controls.metric.selection[] == "temperature"
        @test colorbar.label[] == "Temperature (°C)"
    end
    @testset "the metric menu recolours, and none leaves the Tiles plain" begin
        controls.metric.i_selected[] = 3  # activity, which is no standard quantity
        @test plot.quantity[] === nothing
        @test colorbar.label[] == "activity"
        controls.metric.i_selected[] = 4  # power, a standard quantity
        @test plot.quantity[] === CalvanaPlots.POWER
        @test colorbar.label[] == "Power (W)"
        controls.metric.i_selected[] = 2  # temperature again
        @test colorbar.label[] == "Temperature (°C)"
        controls.metric.i_selected[] = 1  # none
        @test all(isnan, Makie.to_value(plot.tile_values))
    end
    @testset "in the engine's units, the metrics in K and the colour bar saying so" begin
        kelvin = chipviewer(
            chip, catalog; metrics=(temperature=[333.15, 363.15],), units=:engine
        )
        bar = only(filter(block -> block isa Makie.Colorbar, kelvin.figure.content))
        @test bar.label[] == "Temperature (K)"
        # The bar holds the range in single precision.
        @test all(isapprox.(Tuple(bar.limits[]), (273.15, 393.15); atol=1e-4))
        @test_throws "units is :si" chipviewer(chip, catalog; units=:si)
        @testset "a metric chosen from the menu is labelled in K too" begin
            # Named apart from the viewer the later testsets read.
            menu = chipviewer(
                chip,
                catalog;
                metrics=(power=[1.0, 2.0], temperature=[333.15, 363.15]),
                units=:engine,
            )
            menu_bar = only(filter(block -> block isa Makie.Colorbar, menu.figure.content))
            @test menu_bar.label[] == "Power (W)"
            menu.controls.metric.i_selected[] = 3  # temperature
            @test menu_bar.label[] == "Temperature (K)"
        end
    end
    @testset "the hint and the titles take the style's look" begin
        labels = filter(block -> block isa Makie.Label, figure.content)
        hint = only(filter(label -> startswith(label.text[], "drag:"), labels))
        @test hint.fontsize[] == CalvanaPlots._STYLE.label_fontsize
        @test hint.color[] == Makie.to_color(CalvanaPlots._STYLE.hint_color)
        title = only(filter(label -> label.text[] == "Layers", labels))
        @test title.font[] === CalvanaPlots._STYLE.title_font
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
    @testset "each slider and toggle drives its own attribute" begin
        Makie.set_close_to!(controls.radial, 0.5)
        @test plot.radial[] ≈ 0.5 && plot.explode[] == 0
        Makie.set_close_to!(controls.explode, 0.7)  # snaps to the slider's nearest step
        @test plot.explode[] == controls.explode.value[] > 0
        Makie.set_close_to!(controls.thickness, 0.3)
        @test plot.thickness_blend[] ≈ 0.3
        controls.relative.active[] = true
        @test plot.relative[]
        controls.names.active[] = false
        @test !plot.show_names[]
    end
    events = Makie.events(figure)
    function click!(position)
        events.mouseposition[] = Tuple(Float64.(position))
        events.mousebutton[] = Makie.MouseButtonEvent(Makie.Mouse.left, Makie.Mouse.press)
        events.mousebutton[] = Makie.MouseButtonEvent(Makie.Mouse.left, Makie.Mouse.release)
        return nothing
    end
    @testset "a click beside the chip clears the selection, ahead of the camera" begin
        # The camera takes the clicks in the scene, so the viewer once never saw one there.
        CalvanaPlots._apply_selection!(plot, (selection=[1], centre=1))
        (; origin, widths) = scene.scene.viewport[]
        click!(origin .+ widths ./ 2)
        @test isempty(plot.selection[])
    end
    @testset "a click outside the scene, the mouse at a tuple, leaves the selection" begin
        # Makie gives the mouse position as a tuple, which a release once subtracted from a
        # point, throwing on every click on the panel.
        CalvanaPlots._apply_selection!(plot, (selection=[1], centre=1))
        click!((1, 1))
        @test plot.selection[] == [1]
    end
    @testset "a drag rotates the view and a click of another button selects nothing" begin
        camera = Makie.cameracontrols(scene.scene)
        (; origin, widths) = scene.scene.viewport[]
        centre = Tuple(Float64.(origin .+ widths ./ 2))
        shifted(dx) = (centre[1] + dx, centre[2])
        function press_release!(from, to, button=Makie.Mouse.left)
            events.mouseposition[] = from
            events.mousebutton[] = Makie.MouseButtonEvent(button, Makie.Mouse.press)
            events.mouseposition[] = to
            events.mousebutton[] = Makie.MouseButtonEvent(button, Makie.Mouse.release)
            return nothing
        end
        CalvanaPlots._apply_selection!(plot, (selection=[1], centre=1))
        eye = camera.eyeposition[]
        press_release!(centre, shifted(40))
        @test camera.eyeposition[] != eye   # the camera got the drag
        @test plot.selection[] == [1]       # and the viewer took it for no click
        press_release!(centre, shifted(3.5))
        @test plot.selection[] == [1]
        press_release!(centre, shifted(3))
        @test isempty(plot.selection[])
        CalvanaPlots._apply_selection!(plot, (selection=[1], centre=1))
        press_release!(centre, centre, Makie.Mouse.right)
        @test plot.selection[] == [1]
    end
    @testset "a click's selection sets the selection and the explode's centre" begin
        CalvanaPlots._apply_selection!(plot, (selection=[1], centre=1))
        @test plot.selection[] == [1] && plot.radial_centre[] == 1
    end
    @testset "turning the view looks along the axis, y up when looking down" begin
        CalvanaPlots._turn_view!(scene, Makie.Vec3f(0, 0, 1))
        @test Makie.cameracontrols(scene.scene).upvector[] == Makie.Vec3f(0, 1, 0)
        CalvanaPlots._turn_view!(scene, Makie.Vec3f(1, 0, 0))
        @test Makie.cameracontrols(scene.scene).upvector[] == Makie.Vec3f(0, 0, 1)
    end
    @testset "the inset slider is curved" begin
        Makie.set_close_to!(controls.inset, 0.5)
        @test plot.inset[] ≈ 0.25
    end
end
