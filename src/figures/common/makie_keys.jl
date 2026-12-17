# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# A figure's key, the colour bar and the legend that read its marks, shared by the figures
# of every subject: where it stands beside the axis, and how a later plot in the same axis
# replaces it.
#
# The key stands on a side of the axis's own cell, as Makie places a block on `Right()` or
# `Bottom()`: its width counts as the axis's protrusion, like the axis's tick labels, so
# that axes stacked in one column of a figure keep one width whatever their keys hold, and
# a figure drawn in a cell stays within it. A side is shared with the axis's own labels, so
# the key stands off by the protrusion of every axis in the cell, the second value axis's
# labels among them, and by the style's gap beyond.

"""
    _KeyedAxis

What a figure draws in and keys: a 2D `Makie.Axis`, or a 3D `Makie.LScene`. Every function
of this file taking an `axis` takes either.
"""
const _KeyedAxis = Union{Makie.Axis,Makie.LScene}

"""
    _cell(axis) -> @NamedTuple{layout::Makie.GridLayout, rows, cols}

Return the layout `axis` is placed in and the rows and columns it spans there.
"""
function _cell(axis)
    content = Makie.GridLayoutBase.gridcontent(axis)
    layout = content.parent
    # An axis made in a figure always has a layout; the parent is `nothing` only for a
    # block taken out of one.
    layout isa Makie.GridLayout || throw(AssertionError("an axis in a figure has a layout"))
    return (; layout, rows=content.span.rows, cols=content.span.cols)
end

"""
    _axes_in_cell(axis) -> Vector

Return the axes that share the cell of `axis`, `axis` among them, such as a second value
axis on its right, each a [`_KeyedAxis`](@ref).
"""
function _axes_in_cell(axis)
    (; layout, rows, cols) = _cell(axis)
    return [block for block in Makie.contents(layout[rows, cols]) if block isa _KeyedAxis]
end

"""
    _check_legend(legend)

Throw `ArgumentError` for a `legend` neither `true`, `false` nor `nothing`.
"""
function _check_legend(legend)
    legend isa Union{Bool,Nothing} ||
        throw(ArgumentError("legend is $(repr(legend)); expected true, false or nothing"))
    return nothing
end

"""
    _fits_beside(count::Integer) -> Bool

Return whether a legend of `count` entries stands beside its axis: while it has no more
entries than the style's `legend_max_entries`; a longer one, shown, stands below the axis.
"""
_fits_beside(count::Integer) = count <= _STYLE.legend_max_entries

"""
    _shows_legend(legend, count::Integer) -> Bool

Return whether a legend of `count` entries is shown: as `legend` says where it is `true` or
`false`, and, where it is `nothing`, while it fits beside its axis, as
[`_fits_beside`](@ref) says. Throws as [`_check_legend`](@ref) does.
"""
function _shows_legend(legend, count::Integer)
    _check_legend(legend)
    return something(legend, _fits_beside(count))
end

"""
    _KEYS

The pieces of the key of each axis a figure made, its colour bar, legend and the layouts
holding them, none where it has nothing to show, which a later plot in the axis replaces,
leaving any other block alone. An axis a figure did not make has no entry: a `!` form draws
no key beside an axis of the caller's.
"""
const _KEYS = WeakKeyDict{_KeyedAxis,Vector{WeakRef}}()
# Held by weak references: held strongly, a piece would keep its figure, and so the axis it
# is keyed by, alive, and no figure dropped would ever be freed.

"""
    _FITTED

For each axis with a key, the axes whose labels it is fitted to, the axes in its cell, each
listened to once, so that a key replaced leaves no listener behind.
"""
const _FITTED = WeakKeyDict{_KeyedAxis,Vector{WeakRef}}()
# The listeners read the key through `_KEYS` when they fire, rather than holding its pieces:
# a listener lives as long as the observable it listens to, which is an axis's own, and one
# that held a piece would keep a deleted key alive and fitted.

"""
    _keyed(axis) -> Bool

Return whether `axis` has a key a figure keeps, made with the axis by a figure's figure form
or position form, so that a `!` form drawing into it updates the key.
"""
_keyed(axis) = haskey(_KEYS, axis)

"""
    _key_of(axis) -> Vector{Any}

Return the pieces of the key a figure made for `axis`, its colour bar, legend and the
layouts holding them; none where it made no key.
"""
function _key_of(axis)
    references = get(_KEYS, axis, WeakRef[])
    return Any[reference.value for reference in references if reference.value !== nothing]
end

"""
    _key_piece(axis, T::Type) -> Union{T,Nothing}

Return the piece of type `T` of the key a figure made for `axis`, such as its
`Makie.Legend` or its `Makie.Colorbar`, and `nothing` where it holds none.
"""
function _key_piece(axis, T::Type)
    pieces = _key_of(axis)
    index = findfirst(piece -> piece isa T, pieces)
    return index === nothing ? nothing : pieces[index]
end

"""
    _legend_of(axis) -> Union{Makie.Legend,Nothing}

Return the legend of the key a figure made for `axis`, and `nothing` where it holds none.
"""
_legend_of(axis) = _key_piece(axis, Makie.Legend)

"""
    _clear_key!(axis)

Delete the key a figure made for `axis`, its colour bar, its legend and the layouts holding
them, leaving any other block of the figure where it is.
"""
function _clear_key!(axis)
    pieces = _key_of(axis)
    for block in pieces
        block isa Makie.Block && delete!(block)
    end
    for layout in pieces
        layout isa Makie.GridLayout || continue
        content = Makie.GridLayoutBase.gridcontent(layout)
        content === nothing || Makie.GridLayoutBase.remove_from_gridlayout!(content)
    end
    delete!(_KEYS, axis)
    return nothing
end

"""
    _set_key!(axis; colorbar=nothing, legend=nothing)

Replace the key a figure made for `axis` by one of `colorbar` and `legend`, or by none where
both are `nothing` or the legend is empty; either way, `axis` is keyed from then on, as
[`_keyed`](@ref) says.

`colorbar` holds the keywords of a Makie `Colorbar`, and `plot` where it reads a plot's
colours. `legend` holds `elements` and `labels`, one each per entry, and is shown as given:
whether a figure shows its legend is for the figure to decide, with
[`_shows_legend`](@ref).

The colour bar, and a legend that fits beside the axis, as [`_fits_beside`](@ref) says,
stand to the right of the axis, side by side; a longer legend stands below it, across, its
entries wrapping into as many rows as the axis's width needs. Both stand off the labels of
every axis in the cell by the style's `key_gap`, again whenever the labels or the axis's
size change.
"""
function _set_key!(axis; colorbar=nothing, legend=nothing)
    _clear_key!(axis)
    legend !== nothing && isempty(legend.labels) && (legend = nothing)
    pieces = Any[]
    _KEYS[axis] = WeakRef[]
    colorbar === nothing && legend === nothing && return nothing
    below = legend !== nothing && !_fits_beside(length(legend.labels))
    if colorbar !== nothing || (legend !== nothing && !below)
        right = _key_layout(axis, Makie.Right())
        push!(pieces, right)
        column = 0
        if colorbar !== nothing
            push!(pieces, _key_colorbar(right[1, column += 1], colorbar))
        end
        if legend !== nothing && !below
            push!(
                pieces, Makie.Legend(right[1, column += 1], legend.elements, legend.labels)
            )
        end
    end
    if below
        under = _key_layout(axis, Makie.Bottom())
        push!(pieces, under)
        push!(
            pieces,
            Makie.Legend(
                under[1, 1],
                legend.elements,
                legend.labels;
                orientation=:horizontal,
                tellwidth=false,
            ),
        )
    end
    _KEYS[axis] = WeakRef.(pieces)
    _listen!(axis)
    _fit_key!(axis)
    return nothing
end

"""
    _add_to_key!(parts, plot, axis)

Add to `parts` what `plot`, drawn in `axis`, shows in the axis's key: `parts.colorbar[]`,
the keywords of its colour bar, where none is set yet; and its entries, pushed onto
`parts.elements` and `parts.labels`, where its `legend` asks for them. `parts.unnamed[]`
counts the groups drawn with no name so far, for a figure that numbers them across the
axis. A figure adds a method; any other plot adds nothing.
"""
_add_to_key!(parts, plot, axis) = nothing

"""
    _refresh_key!(axis)

Make the key of `axis` anew, in place of the one there, from every figure drawn in it and in
the axes sharing its cell, in the order they were drawn, as [`_add_to_key!`](@ref) gives
their parts: one legend of every figure's entries, and the colour bar of the first figure
that draws one.
"""
function _refresh_key!(axis)
    parts = (; colorbar=Ref{Any}(nothing), elements=Any[], labels=Any[], unnamed=Ref(0))
    for plot in _drawn_in_order(axis)
        _add_to_key!(parts, plot, axis)
    end
    legend = (; elements=parts.elements, labels=parts.labels)
    _set_key!(axis; colorbar=parts.colorbar[], legend)
    return nothing
end

"""
    _DRAWN

The order each plot of a keyed axis was drawn in, a number from one count, so that the key
follows it across the axes of a cell, a second value axis's plots among them.
"""
const _DRAWN = WeakKeyDict{Makie.Plot,Int}()
# A plot is numbered at the first key made after it is drawn, which every figure makes
# straight after drawing into a keyed axis: the order of numbering is the order of drawing.

"""
    _drawn_in_order(axis) -> Vector{Makie.Plot}

Return the plots drawn in `axis` and in the axes sharing its cell, in the order they were
drawn, numbering in `_DRAWN` those drawn since the last key was made.
"""
function _drawn_in_order(axis)
    plots = [plot for ax in _axes_in_cell(axis) for plot in ax.scene.plots]
    next = maximum(values(_DRAWN); init=0)
    for plot in plots
        haskey(_DRAWN, plot) || (_DRAWN[plot] = (next += 1))
    end
    return sort(plots; by=plot -> _DRAWN[plot])
end

"""
    _key_layout(axis, side) -> Makie.GridLayout

Make the layout a key stands in, on `side` of the cell of `axis`, `Right()` or `Bottom()`,
[`_fit_key!`](@ref) setting how far it stands off.
"""
function _key_layout(axis, side)
    (; layout, rows, cols) = _cell(axis)
    return Makie.GridLayout(
        layout[rows, cols, side]; halign=:left, valign=side isa Makie.Right ? :center : :top
    )
end

"""
    _listen!(axis)

Fit the key of `axis` again whenever its size or the labels of an axis in its cell change,
listening once to each, so that a key replaced leaves no listener behind.
"""
function _listen!(axis)
    if !haskey(_FITTED, axis)
        _FITTED[axis] = WeakRef[]
        Makie.on(_ -> _fit_key!(axis), axis.scene.viewport)
    end
    listened = [reference.value for reference in _FITTED[axis]]
    for ax in _axes_in_cell(axis)
        any(other -> other === ax, listened) && continue
        push!(_FITTED[axis], WeakRef(ax))
        Makie.on(_ -> _fit_key!(axis), ax.layoutobservables.protrusions)
    end
    return nothing
end

"""
    _fit_key!(axis)

Fit the key of `axis` to the axis as it stands: each of its layouts standing off, on its
side, by the protrusion there of every axis in the cell and the style's `key_gap`; and a
legend below the axis wrapping into as many rows as the axis's width needs.
"""
function _fit_key!(axis)
    pieces = _key_of(axis)
    for layout in pieces
        layout isa Makie.GridLayout || continue
        content = Makie.GridLayoutBase.gridcontent(layout)
        content === nothing && continue
        alignment = _key_alignment(axis, content.side)
        layout.alignmode[] == alignment && continue
        layout.alignmode[] = alignment
        # A layout does not listen to its own alignment: it is laid out anew only when told.
        Makie.GridLayoutBase.update!(layout)
    end
    for legend in pieces
        legend isa Makie.Legend && legend.orientation[] === :horizontal || continue
        rows = _legend_rows(legend, axis.scene.viewport[].widths[1])
        legend.nbanks[] == rows || (legend.nbanks[] = rows)
    end
    return nothing
end

"""
    _key_alignment(axis, side) -> Makie.Outside

Return how a key on `side` of the cell of `axis` stands off: by the largest protrusion on
that side of the axes in the cell, their labels, and the style's `key_gap` beyond.
"""
function _key_alignment(axis, side)
    reach = maximum(_axes_in_cell(axis)) do ax
        protrusion = ax.layoutobservables.protrusions[]
        return side isa Makie.Right ? protrusion.right : protrusion.bottom
    end
    offset = reach + _STYLE.key_gap
    return if side isa Makie.Right
        Makie.Outside(offset, 0, 0, 0)
    else
        Makie.Outside(0, 0, 0, offset)
    end
end

"""
    _legend_rows(legend::Makie.Legend, width::Real) -> Int

Return how many rows a legend across needs to fit `width` pixels: as many entries in a row
as fit, each as wide as its patch, the gap to its label and its longest label, reckoned at
the style's `glyph_width` of the legend's label size per character, with the legend's gap
between entries.
"""
function _legend_rows(legend, width::Real)
    labels = [entry.label[] for group in legend.entrygroups[] for entry in last(group)]
    isempty(labels) && return 1
    longest = maximum(label -> length(string(label)), labels)
    entry =
        legend.patchsize[][1] +
        legend.patchlabelgap[] +
        _STYLE.glyph_width * legend.labelsize[] * longest
    gap = legend.colgap[]
    across = max(1, floor(Int, (width + gap) / (entry + gap)))
    return cld(length(labels), across)
end

"""
    _key_colorbar(position, attributes) -> Makie.Colorbar

Make a colour bar at `position` with the keywords in `attributes`, reading the colours of
the plot `attributes.plot` where it names one.
"""
function _key_colorbar(position, attributes)
    haskey(attributes, :plot) || return Makie.Colorbar(position; attributes...)
    rest = (; (key => value for (key, value) in pairs(attributes) if key !== :plot)...)
    return Makie.Colorbar(position, attributes.plot; rest...)
end
