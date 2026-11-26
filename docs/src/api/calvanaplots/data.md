# Data

Internal names that turn the engine's data into the numbers a figure needs, free of Makie: each
*Layer*'s geometry, the quantities and their colour ranges, one value per *Tile*, and how
*Tiles* are grouped. They are not part of the API and may change in any release.

```@autodocs
Modules = [CalvanaPlots]
Public = false
Pages = [
    "data/common/stack_geometry.jl",
    "data/common/quantities.jl",
    "data/common/tile_values.jl",
    "data/common/groupings.jl",
]
```
