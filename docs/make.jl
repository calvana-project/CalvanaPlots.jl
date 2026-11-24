# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using CalvanaPlots
using Documenter

DocMeta.setdocmeta!(CalvanaPlots, :DocTestSetup, :(using CalvanaPlots); recursive=true)

makedocs(;
    modules=[CalvanaPlots],
    authors="gv.bambini@gmail.com",
    sitename="CalvanaPlots.jl",
    format=Documenter.HTML(;
        canonical="https://calvana-project.github.io/CalvanaPlots.jl",
        edit_link="main",
        assets=String[],
    ),
    pages=["Home" => "index.md"],
)

deploydocs(; repo="github.com/calvana-project/CalvanaPlots.jl", devbranch="main")
