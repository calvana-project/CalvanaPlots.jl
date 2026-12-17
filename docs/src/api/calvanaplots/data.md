# Data

Internal names that turn the engine's data into the numbers a figure needs, free of Makie:
when two numbers are the same, each *Layer*'s geometry, the one seam every conversion from
the engine's units goes through, the quantities, one value per *Tile*, how *Tiles* are
grouped, the units values are shown in, the downsampling of a long series, a run's series,
and where a section draws each *Layer* and a column's values, where a sweep's line crosses a
limit, the front of a trade-off, which sources link to which targets, and where a Sankey
diagram draws its bars and ribbons. They are not part of the API and may change in any
release.

```@autodocs
Modules = [CalvanaPlots]
Public = false
Pages = [
    "data/common/equivalence.jl",
    "data/common/stack_geometry.jl",
    "data/common/engine_units.jl",
    "data/common/quantities.jl",
    "data/common/tile_values.jl",
    "data/common/groupings.jl",
    "data/common/units.jl",
    "data/common/downsampling.jl",
    "data/common/excursions.jl",
    "data/common/tile_groups.jl",
    "data/common/run_groups.jl",
    "data/common/names.jl",
    "data/common/moments.jl",
    "data/series/run_series.jl",
    "data/series/group_series.jl",
    "data/series/lead_series.jl",
    "data/maps/map_values.jl",
    "data/ranks/rank_values.jl",
    "data/lanes/lane_intervals.jl",
    "data/sections/section_levels.jl",
    "data/sections/section_columns.jl",
    "data/sweeps/crossings.jl",
    "data/pareto/pareto_front.jl",
    "data/links/link_grid.jl",
    "data/sankey/sankey_layout.jl",
]
```
