# Figures: shared

Internal names every figure shares: the style, held free of Makie, and its colours and Theme
in Makie's terms; the legend a figure stands beside its axis; the colour range; the outlines
of groups and where their names go; the room an axis leaves for the names beside its
marks. They are not part of the API and may change in any
release.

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
    "figures/common/label_room.jl",
]
```
