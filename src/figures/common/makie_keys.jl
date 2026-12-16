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
    _axes_in_cell(axis) -> Vector{Makie.Axis}

Return the axes that share the cell of `axis`, `axis` among them, such as a second value
axis on its right.
"""
function _axes_in_cell(axis)
    (; layout, rows, cols) = _cell(axis)
    return [block for block in Makie.contents(layout[rows, cols]) if block isa Makie.Axis]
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
    _shows_legend(legend, count::Integer) -> Bool

Return whether a legend of `count` entries is shown: as `legend` says where it is `true` or
`false`, and, where it is `nothing`, while `count` is no more than the style's
`legend_max_entries`. Throws as [`_check_legend`](@ref) does.
"""
function _shows_legend(legend, count::Integer)
    _check_legend(legend)
    return something(legend, count <= _STYLE.legend_max_entries)
end

"""
    _KEYS

The pieces of the key of each axis a figure made, none where it has nothing to show, which
a later plot in the axis replaces, leaving any other block alone. An axis a figure did not
make has no entry: a `!` form draws no key beside an axis of the caller's.
"""
const _KEYS = WeakKeyDict{Makie.Axis,Vector{WeakRef}}()
# Held by weak references: held strongly, a piece would keep its figure, and so the axis it
# is keyed by, alive, and no figure dropped would ever be freed. A listener lives as long as
# the observable it listens to, an axis's own.

"""
    _keyed(axis) -> Bool

Return whether `axis` has a key a figure keeps, made with the axis by a figure's figure form
or position form, so that a `!` form drawing into it updates the key.
"""
_keyed(axis) = haskey(_KEYS, axis)

"""
    _key_of(axis) -> Vector{Any}

Return the pieces of the key a figure made for `axis`, its colour bar, legend and the
layouts holding them, and the listeners that keep them fitted; none where it made no key.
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
them, and stop the listeners fitting them, leaving any other block of the figure where it
is.
"""
function _clear_key!(axis)
    pieces = _key_of(axis)
    for listener in pieces
        listener isa Makie.Observables.ObserverFunction && Makie.off(listener)
    end
    for block in pieces
        block isa Makie.Block && delete!(block)
    end
    for layout in pieces
        layout isa Makie.GridLayout || continue
        Makie.GridLayoutBase.remove_from_gridlayout!(
            Makie.GridLayoutBase.gridcontent(layout)
        )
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

The colour bar, and a legend of no more entries than the style's `legend_max_entries`, stand
to the right of the axis, side by side; a longer legend stands below it, across, its entries
wrapping into as many rows as the axis's width needs, again on a resize.
"""
function _set_key!(axis; colorbar=nothing, legend=nothing)
    _clear_key!(axis)
    legend !== nothing && isempty(legend.labels) && (legend = nothing)
    pieces = Any[]
    _KEYS[axis] = WeakRef[]
    colorbar === nothing && legend === nothing && return nothing
    long = legend !== nothing && length(legend.labels) > _STYLE.legend_max_entries
    if colorbar !== nothing || (legend !== nothing && !long)
        right = _key_layout!(pieces, axis, Makie.Right())
        column = 0
        if colorbar !== nothing
            push!(pieces, _key_colorbar(right[1, column += 1], colorbar))
        end
        if legend !== nothing && !long
            push!(
                pieces, Makie.Legend(right[1, column += 1], legend.elements, legend.labels)
            )
        end
    end
    if long
        below = _key_layout!(pieces, axis, Makie.Bottom())
        _wrapped_legend!(pieces, below[1, 1], axis, legend.elements, legend.labels)
    end
    _KEYS[axis] = WeakRef.(pieces)
    return nothing
end

"""
    _key_layout!(pieces, axis, side) -> Makie.GridLayout

Make the layout a key stands in, on `side` of the cell of `axis`, `Right()` or `Bottom()`,
standing off by the protrusion on that side of every axis in the cell and the style's
`key_gap`, again whenever a protrusion changes; push it and its listeners onto `pieces`.
"""
function _key_layout!(pieces, axis, side)
    (; layout, rows, cols) = _cell(axis)
    protrusions = [ax.layoutobservables.protrusions for ax in _axes_in_cell(axis)]
    function alignment()
        reach = maximum(protrusions) do protrusion
            return side isa Makie.Right ? protrusion[].right : protrusion[].bottom
        end
        offset = reach + _STYLE.key_gap
        return if side isa Makie.Right
            Makie.Outside(offset, 0, 0, 0)
        else
            Makie.Outside(0, 0, 0, offset)
        end
    end
    key = Makie.GridLayout(
        layout[rows, cols, side];
        alignmode=alignment(),
        halign=:left,
        valign=side isa Makie.Right ? :center : :top,
    )
    push!(pieces, key)
    # Set in a listener: a layout takes no observable as its alignment.
    for protrusion in protrusions
        push!(pieces, Makie.on(_ -> (key.alignmode[] = alignment()), protrusion))
    end
    return key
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

"""
    _wrapped_legend!(pieces, position, axis, elements, labels) -> Makie.Legend

Make at `position` a legend across, its entries wrapping into as many rows as the width of
`axis` needs, reckoned from its longest label at the style's `glyph_width` of the legend's
label size per character, again whenever the axis is laid out anew; push it and its
listener onto `pieces`.
"""
function _wrapped_legend!(pieces, position, axis, elements, labels)
    legend = Makie.Legend(
        position, elements, labels; orientation=:horizontal, tellwidth=false
    )
    longest = maximum(label -> length(string(label)), labels)
    function wrap(area)
        entry =
            legend.patchsize[][1] +
            legend.patchlabelgap[] +
            _STYLE.glyph_width * legend.labelsize[] * longest
        gap = legend.colgap[]
        across = max(1, floor(Int, (area.widths[1] + gap) / (entry + gap)))
        rows = cld(length(labels), across)
        legend.nbanks[] == rows || (legend.nbanks[] = rows)
        return nothing
    end
    wrap(axis.scene.viewport[])
    push!(pieces, legend, Makie.on(wrap, axis.scene.viewport))
    return legend
end
