# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using CalvanaPlots
using Documenter

DocMeta.setdocmeta!(
    CalvanaPlots,
    :DocTestSetup,
    :(using CalvanaPlots; using CalvanaPlots: LayerGeometry, stack_geometry);
    recursive=true,
)

makedocs(;
    modules=[CalvanaPlots],
    authors="gv.bambini@gmail.com",
    sitename="CalvanaPlots.jl",
    format=Documenter.HTML(;
        canonical="https://calvana-project.github.io/CalvanaPlots.jl",
        edit_link="main",
        assets=String[],
    ),
    pages=[
        "Home" => "index.md",
        "Glossary" => "glossary.md",
        "API" => [
            "CalvanaPlots" => "api/calvanaplots/module.md",
            "Data" => "api/calvanaplots/data.md",
            "Figures" => [
                "Shared" => "api/calvanaplots/figures/common.md",
                "The 3D view" => "api/calvanaplots/figures/stack3d.md",
                "Values over time" => "api/calvanaplots/figures/series.md",
                "Maps" => "api/calvanaplots/figures/maps.md",
                "Rankings" => "api/calvanaplots/figures/ranks.md",
                "Lanes" => "api/calvanaplots/figures/lanes.md",
                "Sections" => "api/calvanaplots/figures/sections.md",
                "Sweeps" => "api/calvanaplots/figures/sweeps.md",
                "Trade-offs" => "api/calvanaplots/figures/pareto.md",
                "Links" => "api/calvanaplots/figures/links.md",
                "Sankey diagrams" => "api/calvanaplots/figures/sankey.md",
            ],
            "Apps" => "api/calvanaplots/apps.md",
        ],
    ],
)

deploydocs(; repo="github.com/calvana-project/CalvanaPlots.jl", devbranch="main")
