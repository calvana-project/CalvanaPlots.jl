# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# A matrix of links, sources across and targets down, drawn by Makie from what
# `data/links/link_grid.jl` finds.

"""
    linkplot(sources, targets; source_names=nothing, target_names=nothing,
             <keyword arguments>)
    linkplot(chip::CompiledChip, catalog::CompiledCatalog[, selection];
             <keyword arguments>)
    linkplot(position::GridPosition, args...; <keyword arguments>)
    linkplot!(axis, args...; <keyword arguments>)

Draw which sources link to which targets as a matrix: a column per source, a row per target,
and a dot where a link joins them, so that a link that is wrong is a dot in the wrong place
and a link that is missing is a row or a column with no dot. `linkplot` returns the figure,
the axis and the plot; given a `position`, such as `figure[1, 2]`, it draws there and
returns the axis and the plot; `linkplot!` draws into an existing axis, naming its rows and
columns, and returns the plot.

- **Plain names**: `sources[k]` links to `targets[k]`, one entry per link, names of any kind
  compared as `string` writes them, a typed symbol such as an *Activity*'s by its name; a
  link given twice is drawn once. The columns are
  `source_names` and the rows `target_names`, in their order, so that a name with no link
  can be shown; left out, they are the names the links have, in the order they first
  appear. A name given twice is drawn once, with a warning. A link naming one the names
  given leave out adds it after them, with a warning, and it is named in the style's hint
  colour with `(not listed)`.
- **A chip**: the sources are every *Activity* its vocabulary declares, in the order it
  codes them, and the targets each *Leaf*, in the order of the tree, but for a *Leaf* only
  on a *Layer* held at a fixed temperature, which comes last; a *Leaf* links to each
  *Activity* it runs. `selection` takes what [`groupplot`](@ref) takes, a path such as
  `"/GPU"`, a domain, a *Tile*'s number, or a vector of them, each a row, linked to every
  *Activity* one of its *Tiles* runs.

Each column is a line in a group colour, taken in turn by its place; each row a line in one
of two greys, taken in turn, so that a row is followed across. A row or a column with no
link stays in its place as a dashed line in the style's colour of an error, its name in that
colour with `(no link)`, or the words `empty_row` and `empty_column` give. `markersize`
sets the size of a link's dot. Hovering a dot names its link.

`plot.columns[]` and `plot.rows[]` hold the names of the columns and the rows, in order, and
`plot.links[]` each link as its column and its row, by number, sorted by row and then by
column.

# Errors

- `DimensionMismatch` for `targets` with not one per source.
- `ArgumentError` for `source_names` or `target_names` given as one string, and, from a chip, for a `selection` that is empty, names no node or domain of
  the chip, or names a *Tile* it does not hold.

# Examples
```jldoctest
julia> using CalvanaPlots

julia> figure, axis, plot = linkplot(
           ["COMPUTE", "COMPUTE", "MEMORY"], ["/CORE_0", "/CORE_1", "/L2"];
           source_names=["COMPUTE", "MEMORY", "IO"],
           target_names=["/CORE_0", "/CORE_1", "/L2", "/GPU"]);

julia> plot.links[]  # (column, row): IO and /GPU have none
3-element Vector{Tuple{Int64, Int64}}:
 (1, 1)
 (1, 2)
 (2, 3)
```
"""
Makie.@recipe LinkPlot (sources, targets) begin
    "The names of the columns, in order, or `nothing` for those the links have."
    source_names = nothing
    "The names of the rows, in order, or `nothing` for those the links have."
    target_names = nothing
    "What is written beside the name of a column with no link."
    empty_column = "no link"
    "What is written beside the name of a row with no link."
    empty_row = "no link"
    "The size of a link's dot, in pixels."
    markersize = _STYLE.linkplot.markersize
end

"""
    Makie.plot!(plot::LinkPlot)

Draw a [`linkplot`](@ref): each row's line, each column's, a row or a column with no link
dashed in the colour of an error, and a dot for each link.
"""
function Makie.plot!(plot::LinkPlot)
    sources, targets = plot[1][], plot[2][]
    (; columns, rows, links, unlisted_columns, unlisted_rows) = _link_grid(
        sources,
        targets,
        Makie.to_value(plot.source_names),
        Makie.to_value(plot.target_names),
    )
    Makie.add_constant!(plot.attributes, :columns, columns)
    Makie.add_constant!(plot.attributes, :rows, rows)
    Makie.add_constant!(plot.attributes, :links, links)
    Makie.add_constant!(plot.attributes, :unlisted_columns, unlisted_columns)
    Makie.add_constant!(plot.attributes, :unlisted_rows, unlisted_rows)

    ncolumns, nrows = length(columns), length(rows)
    linked_columns = Set(first.(links))
    linked_rows = Set(last.(links))
    palette = _group_colors()
    column_color(column) = palette[mod1(column, length(palette))]
    error_rgba = Makie.to_color(_STYLE.error_color)
    row_colors = Makie.to_color.(collect(_STYLE.linkplot.row_colors))
    across(row) = Makie.Point2f.([0.5, ncolumns + 0.5], _row_position(row, nrows))
    down(column) = Makie.Point2f.(column, [0.5, nrows + 0.5])

    for (kept, linestyle) in ((true, :solid), (false, _STYLE.error_linestyle))
        lines_rows = [row for row in 1:nrows if (row in linked_rows) == kept]
        lines_columns = [col for col in 1:ncolumns if (col in linked_columns) == kept]
        segments = reduce(
            vcat, [across.(lines_rows); down.(lines_columns)]; init=Makie.Point2f[]
        )
        isempty(segments) && continue
        colors = vcat(
            [kept ? row_colors[mod1(row, 2)] : error_rgba for row in lines_rows],
            [kept ? column_color(col) : error_rgba for col in lines_columns],
        )
        Makie.linesegments!(
            plot,
            segments;
            color=repeat(colors; inner=2),
            linewidth=kept ? _STYLE.linkplot.line_width : _STYLE.linkplot.error_width,
            linestyle,
            inspectable=false,
        )
    end

    isempty(links) && return plot
    Makie.scatter!(
        plot,
        [Makie.Point2f(column, _row_position(row, nrows)) for (column, row) in links];
        color=[column_color(column) for (column, _) in links],
        markersize=plot.markersize,
        strokecolor=_STYLE.linkplot.dot_stroke_color,
        strokewidth=_STYLE.linkplot.dot_strokewidth,
        inspector_label=(_, k, _) -> "$(columns[links[k][1]]) → $(rows[links[k][2]])",
    )
    return plot
end

"""
    _row_position(row::Integer, nrows::Integer) -> Int

Return where a matrix of links draws its `row`th row, of `nrows`, up the axis: the first at
the top.
"""
_row_position(row::Integer, nrows::Integer) = nrows - row + 1

"""
    _name_links!(axis, plot::LinkPlot)

Name the columns and the rows of `plot` on `axis`'s ticks: a column in its line's colour, a
row in the axis's own colour, a column or a row with no link in the colour of an error, with
what the plot writes beside an empty one, and one the names given left out in the hint
colour, `(not listed)`.
"""
function _name_links!(axis, plot)
    columns, rows, links = plot.columns[], plot.rows[], plot.links[]
    linked_columns = Set(first.(links))
    linked_rows = Set(last.(links))
    palette = _group_colors()
    error_rgba = Makie.to_color(_STYLE.error_color)
    hint = Makie.to_color(_STYLE.hint_color)
    empty_column = Makie.to_value(plot.empty_column)
    empty_row = Makie.to_value(plot.empty_row)
    unlisted_columns, unlisted_rows = plot.unlisted_columns[], plot.unlisted_rows[]
    function column_name(column, name)
        column in linked_columns ||
            return Makie.rich("$name\n($empty_column)"; color=error_rgba)
        color = palette[mod1(column, length(palette))]
        column in unlisted_columns || return Makie.rich(name; color)
        return Makie.rich(Makie.rich(name; color), Makie.rich("\n(not listed)"; color=hint))
    end
    function row_name(row, name)
        row in linked_rows || return Makie.rich("$name  ($empty_row)"; color=error_rgba)
        row in unlisted_rows || return Makie.rich(name)
        return Makie.rich(name, Makie.rich("  (not listed)"; color=hint))
    end
    axis.xticks = (
        collect(1:length(columns)),
        [column_name(column, name) for (column, name) in enumerate(columns)],
    )
    axis.yticks = (
        [_row_position(row, length(rows)) for row in eachindex(rows)],
        [row_name(row, name) for (row, name) in enumerate(rows)],
    )
    return nothing
end

"""
    Makie.args_preferred_axis(::Type{<:LinkPlot}, sources, targets)

Let `linkplot(sources, targets)` draw into a 2D `Axis`.
"""
Makie.args_preferred_axis(::Type{<:LinkPlot}, sources, targets) = Makie.Axis

function linkplot!(
    axis::Makie.Axis, sources::AbstractVector, targets::AbstractVector; kwargs...
)
    # Written as strings before Makie converts the arguments, which fails on a vector of
    # mixed kinds, such as symbols and numbers.
    names = (
        String[_link_name(name) for name in sources],
        String[_link_name(name) for name in targets],
    )
    plot = Makie.plot!(axis, LinkPlot(names, Dict{Symbol,Any}(kwargs)))
    _name_links!(axis, plot)
    return plot
end

function linkplot!(
    axis::Makie.Axis,
    chip::CompiledChip,
    catalog::CompiledCatalog,
    selection=nothing;
    kwargs...,
)
    (; sources, targets, source_names, target_names) = _chip_links(chip, catalog, selection)
    return linkplot!(axis, sources, targets; source_names, target_names, kwargs...)
end

function linkplot(
    sources::AbstractVector, targets::AbstractVector; figure=(;), axis=(;), kwargs...
)
    return _linkplot_figure(figure, axis, (sources, targets), kwargs)
end

function linkplot(
    chip::CompiledChip,
    catalog::CompiledCatalog,
    selection=nothing;
    figure=(;),
    axis=(;),
    kwargs...,
)
    return _linkplot_figure(figure, axis, (chip, catalog, selection), kwargs)
end

"""
    _linkplot_figure(figure, axis, args, attributes) -> Makie.FigureAxisPlot

Make a figure with the attributes `figure`, and draw a matrix of links of `args` in its
first cell with an axis of the attributes `axis`.
"""
function _linkplot_figure(figure, axis, args, attributes)
    fig = Makie.Figure(; figure...)
    ax, plot = _linkplot_in!(Makie.GridLayout(fig[1, 1]), axis, args, attributes)
    return Makie.FigureAxisPlot(fig, ax, plot)
end

function linkplot(position::Makie.GridPosition, args...; axis=(;), kwargs...)
    layout = Makie.GridLayout(position)
    return Makie.AxisPlot(_linkplot_in!(layout, axis, args, kwargs)...)
end

"""
    _linkplot_in!(layout, axis, args, attributes) -> Tuple

Draw a matrix of links in `layout`: an axis with the attributes `axis`, its columns named
along the top, slanted, and no grid but the matrix's own lines. Return the axis and the
plot.
"""
function _linkplot_in!(layout, axis, args, attributes)
    ax = Makie.Axis(
        layout[1, 1];
        xaxisposition=:top,
        xticklabelrotation=_STYLE.linkplot.column_name_rotation,
        xgridvisible=false,
        ygridvisible=false,
        leftspinevisible=false,
        rightspinevisible=false,
        topspinevisible=false,
        bottomspinevisible=false,
        xticksvisible=false,
        yticksvisible=false,
        axis...,
    )
    plot = linkplot!(ax, args...; attributes...)
    return ax, plot
end
