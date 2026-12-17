# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The style's plug into Makie: the one place outside a recipe where the style's plain
# values become Makie's colours and Theme.

"""
    _group_colors() -> Vector{Makie.RGBAf}

Return the colours groups take in turn, in the style's order: its first colours, then
every colour of the colormap it names after them, in the colormap's order.
"""
function _group_colors()
    (; first, then) = _STYLE.group_colors
    return vcat(Makie.to_color.(collect(first)), Makie.to_colormap(then))
end

"""
    _group_color(colors, k::Integer) -> Makie.RGBAf

Return the colour of the `k`-th group, its turn in `colors`, such as those
[`_group_colors`](@ref) returns: the first again past the last.
"""
_group_color(colors, k::Integer) = Makie.to_color(colors[mod1(k, length(colors))])

"""
    calvana_theme() -> Makie.Theme

Return a Makie `Theme` with CalvanaPlots' look: its colours for groups, in turn, its line
width and marker size, its colormap, and its colour for a missing value. Every CalvanaPlots
figure has this look already; the Theme gives it to plots made with Makie's own functions,
such as a bar chart beside a CalvanaPlots figure.

Note that loading CalvanaPlots does not change Makie's theme: use the Theme in `with_theme`
for one figure, or `set_theme!` for every figure that follows.

# Examples
```jldoctest
julia> using CalvanaPlots: calvana_theme; using Makie

julia> figure, axis, points = with_theme(calvana_theme()) do
           scatter(1:3, [4.0, 2.0, 3.0])
       end;

julia> Float64(first(points.markersize[]))  # the style's size; Makie's own is 9
6.0
```
"""
function calvana_theme()
    return Makie.Theme(;
        palette=(; color=_group_colors()),
        colormap=_STYLE.other_quantity.colormap,
        nan_color=_STYLE.no_value,
        linewidth=_STYLE.line_width,
        markersize=_STYLE.markersize,
        Lines=(; linewidth=_STYLE.line_width),
        Scatter=(; markersize=_STYLE.markersize),
        Heatmap=(; nan_color=_STYLE.no_value),
    )
end
