# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The checks of what a caller gives a 3D view, free of any plotting library. Each throws the
# error a caller is told to expect; the view runs them on the values given where it is made,
# and again whenever one changes.

"""
    _check_color(color)

Throw `ArgumentError` for a `color` that is a vector of anything but numbers: a vector colours
by value, one colour is given alone.
"""
function _check_color(color)
    color isa AbstractVector &&
        !(eltype(color) <: Real) &&
        throw(
            ArgumentError(
                "color is a vector of $(eltype(color)); expected numbers, one per Tile or one per " *
                "state, or a single colour",
            ),
        )
    return nothing
end

"""
    _check_quantity(quantity)

Throw `ArgumentError`, listing the quantities known, for a `quantity` with no standard range;
`nothing` names none.
"""
function _check_quantity(quantity)
    (quantity === nothing || haskey(_STANDARD_RANGES, quantity)) && return nothing
    return throw(
        ArgumentError(
            "no standard colour range for quantity :$quantity; expected one of " *
            join((":$name" for name in sort!(collect(keys(_STANDARD_RANGES)))), ", "),
        ),
    )
end

"""
    _check_inset(inset)

Throw `ArgumentError` for an `inset` outside 0 to 1, the fraction of the largest inset it is.
"""
function _check_inset(inset)
    0 <= inset <= 1 && return nothing
    return throw(
        ArgumentError(
            "inset $inset is not a fraction of the largest inset; expected 0 to 1"
        ),
    )
end

"""
    _check_hidden(hidden)

Throw `ArgumentError` for `hidden` given as a single name rather than a collection of names.
"""
function _check_hidden(hidden)
    hidden isa Union{Symbol,AbstractString} || return nothing
    return throw(
        ArgumentError(
            "hidden is the name $(repr(hidden)); expected a collection of names, such as " *
            "[$(repr(hidden))]",
        ),
    )
end

"""
    _check_attributes(stack::AbstractVector{LayerGeometry}, given::NamedTuple)

Throw the error each value in `given` would raise when drawn, so that a wrong value fails in the
call that gave it: `given` holds `color`, `quantity`, `inset`, `hidden`, `groups`,
`radial_centre` and `couplings`, as a 3D view of `stack` takes them.
"""
function _check_attributes(stack::AbstractVector{LayerGeometry}, given::NamedTuple)
    (; color, quantity, inset, hidden, groups, radial_centre, couplings) = given
    counts = _tile_counts(stack)
    _check_color(color)
    color isa AbstractVector && _tile_values(color, counts)
    _check_quantity(quantity)
    _check_inset(inset)
    _check_hidden(hidden)
    # With no groups, each Tile is a group of its own, so the centre is a Tile.
    _group_shifts(stack, something(groups, 1:(counts.ntiles)), 0.0, radial_centre)
    couplings === nothing || _coupling_anchors(stack, couplings)
    return nothing
end
