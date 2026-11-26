# What is drawn

Internal names that compute what a 3D view draws, free of Makie: the boxes, the colour range,
the placement, the outlines and the coupling lines. They are not part of the API and may change
in any release.

```@autodocs
Modules = [CalvanaPlots]
Public = false
Pages = [
    "data/common/stack_geometry.jl",
    "scene/tile_colors.jl",
    "figures/stack3d/placement.jl",
    "figures/common/outlines.jl",
    "figures/stack3d/couplings.jl",
    "scene/viewer_logic.jl",
    "scene/checks.jl",
]
```
