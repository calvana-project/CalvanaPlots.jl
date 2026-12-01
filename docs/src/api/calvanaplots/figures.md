# Figures

Internal names that decide what a figure draws, free of Makie (the style, the colour
range, the outlines, which *Layers* are drawn, where each box is placed, the coupling lines,
the lines of series over time, the checks of what a caller gives), and the recipes that draw
it with Makie, with the style's colours and Theme in Makie's terms. They are not part of the
API and may change in any release.

```@autodocs
Modules = [CalvanaPlots]
Public = false
Pages = [
    "figures/common/style.jl",
    "figures/common/makie_style.jl",
    "figures/common/makie_legends.jl",
    "figures/common/colors.jl",
    "figures/common/outlines.jl",
    "figures/common/group_centres.jl",
    "figures/stack3d/visibility.jl",
    "figures/stack3d/placement.jl",
    "figures/stack3d/couplings.jl",
    "figures/stack3d/checks.jl",
    "figures/stack3d/stackplot3d.jl",
    "figures/series/series_lines.jl",
    "figures/series/timeplot.jl",
    "figures/series/groupplot.jl",
    "figures/series/leadplot.jl",
    "figures/maps/tilemap.jl",
    "figures/ranks/rankplot.jl",
]
```
