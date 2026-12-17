# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

"""
    CalvanaPlots

Plots of what CalvanaEngine describes and runs, drawn with Makie. Load a Makie backend
(GLMakie for a window, WGLMakie for the browser, CairoMakie for files) to display them.

Exports `stackplot3d` and `stackplot3d!`, the 3D view of a chip's stack, `chipviewer`, that
view with its controls, `timeplot` and `timeplot!`, values over time, and `linkcolors!`, one
colour range over several plots.
[`stack_geometry`](@ref) and [`LayerGeometry`](@ref), what the 3D view draws, are public,
and so are [`Quantity`](@ref) and the standard quantities, such as [`TEMPERATURE`](@ref),
what a figure's values are and the unit they are shown in, and [`calvana_theme`](@ref), the
package's look for plots made with Makie's own functions.
"""
module CalvanaPlots

using CalvanaEngine: ChipRun, power_density, tile_power
using CalvanaEngine.Catalog: Catalog, CompiledCatalog, describe, leafpath
using CalvanaEngine.Compile: CompiledChip, codes, edges, interface, layer, layer_properties
using CalvanaEngine.Compile:
    activity_map, metres_per_unit, nlayers, ntiles, regions, vertical
using CalvanaEngine.Geometry: AARect, AARegion, area, shapes
using CalvanaEngine.Stack: Layer
using CalvanaEngine.Simulation: Simulation, AbstractSimulationRecord, SimulationRecord
using CalvanaEngine.Simulation:
    dynamic_power_per_step, static_power_per_step, tile_temperatures
using CalvanaEngine.Vocabulary:
    AbstractTypedSymbol,
    ActivityName,
    ClockDomain,
    PowerModelType,
    VoltageDomain,
    declared_symbols
using Makie: Makie
using Printf: Printf
using Statistics: mean, median, median!

# --- data: from the engine's data to the numbers a figure needs, free of Makie ----------
include("data/common/stack_geometry.jl")
include("data/common/engine_units.jl")
include("data/common/quantities.jl")
include("data/common/tile_values.jl")
include("data/common/groupings.jl")
include("data/common/units.jl")
include("data/common/downsampling.jl")
include("data/common/excursions.jl")
include("data/common/tile_groups.jl")
include("data/common/run_groups.jl")
include("data/common/names.jl")
include("data/common/moments.jl")
include("data/series/run_series.jl")
include("data/series/group_series.jl")
include("data/series/lead_series.jl")
include("data/maps/map_values.jl")
include("data/ranks/rank_values.jl")
include("data/lanes/lane_intervals.jl")
include("data/sections/section_levels.jl")
include("data/sections/section_columns.jl")
include("data/sweeps/crossings.jl")
include("data/pareto/pareto_front.jl")
include("data/links/link_grid.jl")
include("data/sankey/sankey_layout.jl")

# --- figures: what a figure draws, and the recipe that draws it -------------------------
include("figures/common/style.jl")
include("figures/common/makie_style.jl")
include("figures/common/makie_keys.jl")
include("figures/common/makie_frame.jl")
include("figures/common/colors.jl")
include("figures/common/value_text.jl")
include("figures/common/outlines.jl")
include("figures/common/group_centres.jl")
include("figures/common/label_room.jl")
include("figures/stack3d/visibility.jl")
include("figures/stack3d/placement.jl")
include("figures/stack3d/couplings.jl")
include("figures/stack3d/checks.jl")
include("figures/stack3d/stackplot3d.jl")
include("figures/series/series_lines.jl")
include("figures/series/timeplot.jl")
include("figures/series/groupplot.jl")
include("figures/series/leadplot.jl")
include("figures/maps/tilemap.jl")
include("figures/ranks/rankplot.jl")
include("figures/ranks/tornadoplot.jl")
include("figures/lanes/laneplot.jl")
include("figures/sections/sectionplot.jl")
include("figures/sweeps/sweepplot.jl")
include("figures/pareto/paretoplot.jl")
include("figures/links/linkplot.jl")
include("figures/sankey/sankeyplot.jl")
# After the figures: it links plots of their types.
include("figures/common/makie_colors.jl")

# --- apps: interactive applications with controls ---------------------------------------
include("apps/chipviewer/interaction.jl")
include("apps/chipviewer/floor.jl")
include("apps/chipviewer/chipviewer.jl")

# --- the 3D view of a chip's stack ------------------------------------------------------
export stackplot3d, stackplot3d!
public LayerGeometry, stack_geometry

# --- values over time -------------------------------------------------------------------
export timeplot, timeplot!, groupplot, groupplot!, leadplot, leadplot!

# --- the map of a Layer -----------------------------------------------------------------
export tilemap, tilemap!

# --- a ranking of groups ----------------------------------------------------------------
export rankplot, rankplot!, tornadoplot, tornadoplot!

# --- lanes of intervals over time -------------------------------------------------------
export laneplot, laneplot!

# --- the stack seen from the side -------------------------------------------------------
export sectionplot, sectionplot!

# --- an answer against the setting runs differ in ---------------------------------------
export sweepplot, sweepplot!

# --- the trade-off between a gain and a cost --------------------------------------------
export paretoplot, paretoplot!

# --- which sources link to which targets ------------------------------------------------
export linkplot, linkplot!

# --- how a total divides and where it goes ----------------------------------------------
export sankeyplot, sankeyplot!

# --- the viewer -------------------------------------------------------------------------
export chipviewer

# --- one colour range over several plots ------------------------------------------------
export linkcolors!

# --- the quantities a figure's values can be --------------------------------------------
public Quantity,
    TEMPERATURE, POWER, POWER_DENSITY, HEAT_FLUX, TEMPERATURE_DIFFERENCE, MARGIN, ENERGY

# --- the style --------------------------------------------------------------------------
public calvana_theme

end
