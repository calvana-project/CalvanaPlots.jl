# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The quantities a value can be, free of any plotting library, and the fixed colour
# range of each.

"""
    _STANDARD_RANGES

The fixed colour range of each quantity a standard view knows, by the name `quantity` takes.
"""
const _STANDARD_RANGES = Dict{Symbol,Tuple{Float64,Float64}}(
    :temperature => (0.0, 120.0),  # in °C
)

"""
    _check_quantity(quantity)

Throw `ArgumentError`, listing the quantities known, for a `quantity` with no standard
range; `nothing` names none.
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
