# CalvanaPlots

[![Dev](https://img.shields.io/badge/docs-dev-blue.svg)](https://calvana-project.github.io/CalvanaPlots.jl/dev/)
[![Build Status](https://github.com/calvana-project/CalvanaPlots.jl/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/calvana-project/CalvanaPlots.jl/actions/workflows/CI.yml?query=branch%3Amain)
[![Coverage](https://codecov.io/gh/calvana-project/CalvanaPlots.jl/branch/main/graph/badge.svg)](https://codecov.io/gh/calvana-project/CalvanaPlots.jl)
[![Aqua](https://raw.githubusercontent.com/JuliaTesting/Aqua.jl/master/badge.svg)](https://github.com/JuliaTesting/Aqua.jl)
[![License](https://img.shields.io/badge/license-Apache--2.0-blue.svg)](LICENSE)

CalvanaPlots is the package the whole Calvana family draws with, so a chip and its runs look
the same whichever package shows them. It draws what the other packages compute, from a chip's
stack in an interactive 3D viewer to its temperatures and power over a run, and leaves the
physics to them. It is built on [Makie](https://docs.makie.org).

**Status:** an early public preview. It is not registered in Julia's General registry yet, and
names may change before the first release.

## Install

Julia 1.12 or later; the engine first, then the plots, then a Makie backend (GLMakie for a
window, WGLMakie for the browser, CairoMakie for files):

```julia
using Pkg
Pkg.add(url="https://github.com/calvana-project/CalvanaEngine.jl")
Pkg.add(url="https://github.com/calvana-project/CalvanaPlots.jl")
Pkg.add("GLMakie")
```

## The figures

| Figure | What it shows |
|---|---|
| [`stackplot3d`](https://calvana-project.github.io/CalvanaPlots.jl/dev/#The-3D-view-of-a-chip%27s-stack) | a chip's stack in 3D, each layer as the boxes of its tiles |
| [`chipviewer`](https://calvana-project.github.io/CalvanaPlots.jl/dev/#The-viewer) | the same view with its controls: metric, layers, explode, groupings, selection |
| [`timeplot`](https://calvana-project.github.io/CalvanaPlots.jl/dev/#Values-over-time) | values over time, tile by tile or by group |
| [`groupplot`](https://calvana-project.github.io/CalvanaPlots.jl/dev/#A-group%27s-line-over-time) | one line per group over time: its hottest tile, or its total power |
| [`leadplot`](https://calvana-project.github.io/CalvanaPlots.jl/dev/#How-far-the-worst-group-stands-out) | how far the worst group stands out from the others |
| [`tilemap`](https://calvana-project.github.io/CalvanaPlots.jl/dev/#The-map-of-a-Layer) | the map of one layer, seen from above |
| [`rankplot`](https://calvana-project.github.io/CalvanaPlots.jl/dev/#A-ranking-of-groups) | a ranking of groups |
| [`tornadoplot`](https://calvana-project.github.io/CalvanaPlots.jl/dev/#What-an-answer-depends-on-most) | what an answer depends on most |
| [`laneplot`](https://calvana-project.github.io/CalvanaPlots.jl/dev/#Lanes-over-time) | lanes over time, a bar for each interval |
| [`sectionplot`](https://calvana-project.github.io/CalvanaPlots.jl/dev/#The-stack-from-the-side) | the stack from the side |
| `sweepplot` | an answer against a setting, over several runs |
| `paretoplot` | a trade-off between a gain and a cost |
| `linkplot` | which inputs feed which blocks |
| `sankeyplot` | how a total divides and where it goes |

## Where next

- [The documentation](https://calvana-project.github.io/CalvanaPlots.jl/dev/): every figure
  above, the [glossary](https://calvana-project.github.io/CalvanaPlots.jl/dev/glossary/) and the
  [API reference](https://calvana-project.github.io/CalvanaPlots.jl/dev/api/calvanaplots/module/).
- [`examples/`](examples/): the viewer on an accelerator of realistic dimensions.
- [CalvanaEngine](https://github.com/calvana-project/CalvanaEngine.jl): the engine that
  describes and runs the chips.
- [calvana-demos](https://github.com/calvana-project/calvana-demos): chips from published
  thermal tools, run with the engine and drawn with the plots.

## Licence

Apache License 2.0: see [LICENSE](LICENSE) and [NOTICE](NOTICE).
