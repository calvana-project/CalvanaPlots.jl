# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The legend a figure stands beside its axis, shared by the figures of several subjects:
# where it goes, and how a later plot in the same axis replaces it.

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
    _legend_cell(axis) -> Makie.GridPosition

Return the cell to the right of `axis` in its layout, after inserting a column there where
anything stands in that cell, whatever its span.
"""
function _legend_cell(axis)
    (; layout, rows, cols) = _cell(axis)
    column = last(cols) + 1
    occupied = any(Makie.contents(layout)) do block
        span = Makie.GridLayoutBase.gridcontent(block).span
        return column in span.cols && !isdisjoint(span.rows, rows)
    end
    occupied && Makie.GridLayoutBase.insertcols!(layout, column, 1)
    return layout[rows, column]
end

"""
    _LEGENDS

The legend a figure made for each axis, if it made one, which a later plot in the axis
replaces, leaving any other legend alone.
"""
const _LEGENDS = WeakKeyDict{Makie.Axis,WeakRef}()
# The legend is held by a weak reference: held strongly, it would keep its figure, and so
# the axis it is keyed by, alive, and no figure dropped would ever be freed.

"""
    _legend_of(axis) -> Union{Makie.Legend,Nothing}

Return the legend a figure made for `axis`, and `nothing` where it made none.
"""
function _legend_of(axis)
    reference = get(_LEGENDS, axis, nothing)
    return reference === nothing ? nothing : reference.value
end

"""
    _set_legend!(axis, elements, labels)

Replace the legend a figure made for `axis` by one of `elements` named by `labels`, in the
cell to its right, or by none where `labels` is empty.
"""
function _set_legend!(axis, elements, labels)
    old = _legend_of(axis)
    old === nothing || delete!(old)
    delete!(_LEGENDS, axis)
    isempty(labels) && return nothing
    _LEGENDS[axis] = WeakRef(Makie.Legend(_legend_cell(axis), elements, labels))
    return nothing
end
