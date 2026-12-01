# Figures: the 3D view

Internal names of the 3D view of a stack: which *Layers* are drawn, where each box is
placed, the coupling lines, the checks of what a caller gives, and the recipe that draws it.
They are not part of the API and may change in any release.

```@autodocs
Modules = [CalvanaPlots]
Public = false
Pages = [
    "figures/stack3d/visibility.jl",
    "figures/stack3d/placement.jl",
    "figures/stack3d/couplings.jl",
    "figures/stack3d/checks.jl",
    "figures/stack3d/stackplot3d.jl",
]
```
