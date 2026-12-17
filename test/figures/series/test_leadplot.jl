# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

include(joinpath(@__DIR__, "..", "..", "run_fixture.jl"))

const BLOCKS = [92.0 80.0; 75.0 95.0; 71.0 70.0]  # three groups, two times

@testset "a lead's line, coloured by the block that leads" begin
    figure, axis, plot = leadplot([1.0, 2.0], BLOCKS; names=["GPU", "NPU", "IO"])
    @test plot.names[] == ["GPU", "NPU"]
    @test isequal(plot.values[], [17.0 15.0; NaN 15.0])
    colors = CalvanaPlots._group_colors()
    @test Makie.to_value(plot.colors) == [colors[1], colors[2]]  # each block's own colour
    @test axis.ylabel[] == "Lead"
    @testset "a temperature's lead, in K" begin
        figure, axis, plot = leadplot([1.0, 2.0], BLOCKS; quantity=CalvanaPlots.TEMPERATURE)
        @test axis.ylabel[] == "Lead (K)"
        @test plot.values[][1, 1] ≈ 17.0
        kelvin = leadplot(
            [1.0, 2.0], BLOCKS .+ 273.15; quantity=CalvanaPlots.TEMPERATURE, units=:engine
        )
        @test kelvin.axis.ylabel[] == "Lead (K)"
        @test kelvin.plot.values[][1, 1] ≈ 17.0
    end
    @testset "a lead in degrees of another size is in that unit, not in K" begin
        fahrenheit = CalvanaPlots.Quantity(:temperature; unit="°F")
        figure, axis, plot = leadplot([1.0, 2.0], BLOCKS; quantity=fahrenheit)
        # It was labelled K while drawn in degrees Fahrenheit.
        @test axis.ylabel[] == "Lead (°F)"
        @test plot.values[][1, 1] ≈ 17.0
    end
    @testset "a margin leads by its least" begin
        plot = leadplot([1.0, 2.0], BLOCKS; quantity=CalvanaPlots.MARGIN).plot
        @test plot.names[] == ["Series 3"]
    end
    @testset "blocks are a group's reduced series" begin
        series = [92.0 80.0; 60.0 60.0; 75.0 95.0; 71.0 70.0]
        plot = leadplot(
            [1.0, 2.0], series; groups=[1, 1, 2, 3], quantity=CalvanaPlots.TEMPERATURE
        ).plot
        @test plot.values[][1, 1] ≈ 17.0
    end
end

@testset "from a run, the Nodes that part the chip" begin
    (; run) = two_node_run()
    figure, axis, plot = leadplot(run)
    @test issubset(plot.names[], ["CORE", "CACHE"])
    @test axis.ylabel[] == "Lead (K)"
    @test all(value -> isnan(value) || value >= 0, plot.values[])
end

@testset "fewer than two groups draw nothing, with a warning" begin
    (; run) = small_run()
    plot = @test_logs (:warn, r"a lead needs at least two groups") leadplot(run).plot
    @test size(plot.values[], 1) == 0
end

@testset "plain numbers lead by the distance either way" begin
    plot = leadplot([1.0], [0.0; 9.0; 10.0;;]).plot
    @test plot.names[] == ["Series 1"]
    @test plot.values[] == [9.0;;]
end

@testset "each leader keeps its group's own colour" begin
    colors = CalvanaPlots._group_colors()
    margin = leadplot([1.0, 2.0], BLOCKS; quantity=CalvanaPlots.MARGIN).plot
    @test Makie.to_value(margin.colors) == [colors[3]]
    @testset "also in an axis that holds other lines" begin
        figure, axis, first_lines = timeplot([1.0, 2.0], [1.0 2.0])
        lead = leadplot!(axis, [1.0, 2.0], BLOCKS; names=["GPU", "NPU", "IO"])
        @test Makie.to_value(lead.colors) == [colors[1], colors[2]]
    end
end

@testset "a lead's values fail as a timeplot's do" begin
    @test_throws DimensionMismatch leadplot([1.0, 2.0, 3.0], BLOCKS)
    @test_throws DimensionMismatch leadplot([1.0, 2.0], BLOCKS; groups=[1, 2])
    @test_throws ArgumentError leadplot([1.0, 2.0], BLOCKS; names=["a"])
    @test_throws ArgumentError leadplot([1.0, 2.0], BLOCKS; quantity=3)
end

@testset "a length in metres is refused naming the quantity, not the chip's unit size" begin
    # The message named metres_per_unit, which no caller of leadplot gives.
    message =
        "quantity is a length in \"m\", named :length; a figure converts a length " *
        "into \"m\" from the unit of the chip it is measured on, which is not known " *
        "for a quantity's values; expected a length in the chip's own unit, \"\""
    metres = CalvanaPlots.Quantity(:length; unit="m")
    @test_throws message leadplot([1.0, 2.0], BLOCKS; quantity=metres)
    @testset "a length in the chip's own unit is drawn" begin
        own = CalvanaPlots.Quantity(:length; unit="")
        values = leadplot([1.0, 2.0], BLOCKS; quantity=own).plot.values[]
        @test isequal(values, [17.0 15.0; NaN 15.0])
    end
end

@testset "two groups lead by half their difference, with no warning" begin
    plot = @test_logs leadplot([1.0, 2.0], [92.0 80.0; 72.0 60.0]).plot
    @test plot.values[] == [10.0 10.0]
    @test_logs (:warn, r"at least two groups") leadplot([1.0], zeros(0, 1))
end

@testset "the legend names the groups that lead" begin
    figure, axis, plot = leadplot([1.0, 2.0], BLOCKS; names=["GPU", "NPU", "IO"])
    legend = CalvanaPlots._legend_of(axis)
    @test [entry.label[] for entry in legend.entrygroups[][1][2]] == ["GPU", "NPU"]
end

@testset "from a run, a selection and a reduction given" begin
    (; run) = two_node_run()
    plot = leadplot(run, [1, 2]).plot
    # Each Tile named by its Leaf, its Layer and its number.
    @test all(name -> occursin(r"^/SOC/\w+ on \w+ \(Tile [12]\)$", name), plot.names[])
    hottest = leadplot(run).plot
    coolest = leadplot(run; reduction=minimum).plot
    @test !isequal(hottest.values[], coolest.values[])
end

@testset "a figure's attributes reach every series figure" begin
    for draw in (timeplot, groupplot, leadplot)
        figure = draw([1.0, 2.0], BLOCKS; figure=(; size=(300, 200))).figure
        @test size(figure.scene) == (300, 200)
    end
end

@testset "leadplot drawn into a cell of a figure" begin
    figure = Makie.Figure()
    values = [1.0 2.0; 3.0 4.0; 0.0 1.0]
    axis, plot = leadplot(figure[1, 2], [1.0, 2.0], values)
    # A leadplot draws a GroupPlot too, so the lead itself tells the two apart.
    @test plot.values[] == leadplot([1.0, 2.0], values).plot.values[]
end
