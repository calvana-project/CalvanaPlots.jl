```@meta
CurrentModule = CalvanaPlots
```

# CalvanaPlots

Plots of what [CalvanaEngine](https://github.com/calvana-project/CalvanaEngine.jl) describes
and runs, drawn with [Makie](https://docs.makie.org). Load a Makie backend to display them:
GLMakie for a window, WGLMakie for the browser, CairoMakie for files.

## The 3D view of a chip's stack

[`stackplot3d`](@ref) draws each [*Layer*](@ref "Glossary") of a compiled chip as the boxes of
its [*Tiles*](@ref "Glossary"), in a
scene to rotate and zoom. What it draws is computed apart from Makie, by
[`stack_geometry`](@ref):

```julia
using CalvanaEngine, CalvanaPlots, GLMakie

(; chip, catalog) = compile_chip(load_config("chip.yaml"), load_floorplan("floorplan.yaml"))
stackplot3d(chip, catalog)
```

The API is listed under [CalvanaPlots](@ref "CalvanaPlots API"), and the internals on a page of
their own.
