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

## The viewer

[`chipviewer`](@ref) opens the same view with its controls: a metric menu and colour bar,
sliders to explode, thicken, shrink and spread the *Tiles*, a toggle per *Layer*, groupings by
path or by domain, and hover and click selection. Display it in a GLMakie window:

```julia
(; figure) = chipviewer(chip, catalog; metrics=(temperature=T, power=P))
display(figure)
```

`examples/chipviewer.jl` opens it on an accelerator of realistic dimensions.

The API is listed under [CalvanaPlots](@ref "CalvanaPlots API"), and the internals on a page
for each part of the package: [data](@ref "Data"), the numbers a figure needs;
[figures](@ref "Figures"), what a figure draws and its recipe; and [apps](@ref "Apps"), the
viewer.
