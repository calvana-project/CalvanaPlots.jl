# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# Room in an axis for the names written beside its marks, free of any plotting library. A
# name is pinned to its mark in data, but reaches some pixels beyond it on screen; an axis
# that takes its span from the marks alone cuts a name near its edge. The span is widened
# until every name fits, as a scale is expanded to hold its labels.

"""
    _span_with_labels(values, anchors, extents, pixels::Real, toward::Symbol;
                      margin=0.05) -> Tuple{Float64,Float64}

Return the span, low and high, of one axis of `pixels` on screen that holds every one of
`values` and every label: the label at `anchors[k]` reaching `extents[k]` pixels beyond it,
toward the axis's `:high` end or its `:low` one. All are in the axis's own space, a
logarithm on a logarithmic axis. The span is first the values' own, widened by `margin` of
it at each end; then the end the labels reach toward is moved out until each fits. Where a
label is as wide as the axis, or wider, no span holds it, and it is left to the edge.
"""
function _span_with_labels(
    values, anchors, extents, pixels::Real, toward::Symbol; margin=0.05
)
    finite = filter(isfinite, values)
    isempty(finite) && return (0.0, 1.0)
    low, high = Float64.(extrema(finite))
    span = high > low ? high - low : max(abs(high), 1.0)
    low, high = low - margin * span, high + margin * span
    for (anchor, extent) in zip(anchors, extents)
        (isfinite(anchor) && pixels > extent) || continue
        # A label at `anchor`, `extent` pixels long, ends `extent / pixels` of the span
        # beyond it; solved for the moving end with the other held.
        if toward === :high
            high = max(high, (pixels * anchor - extent * low) / (pixels - extent))
        else
            low = min(low, (pixels * anchor - extent * high) / (pixels - extent))
        end
    end
    return (low, high)
end
