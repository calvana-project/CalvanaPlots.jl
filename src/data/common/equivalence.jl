# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# When two numbers are the same in a figure, free of any plotting library: one tolerance for
# every comparison the figures make, as the engine compares within one.

"""
    _EQUIVALENCE

The relative tolerance within which two numbers are the same in a figure: `√eps` of
`Float64`, about `1.5e-8`, the one `isapprox` takes by default and the engine compares
with.
"""
const _EQUIVALENCE = sqrt(eps(Float64))

"""
    _EQUIVALENT_DIGITS

The significant digits that tell apart two numbers [`_EQUIVALENCE`](@ref) does not hold
the same: 8. Past them, two numbers are written alike.
"""
const _EQUIVALENT_DIGITS = ceil(Int, -log10(_EQUIVALENCE))

"""
    _equivalent(a::Real, b::Real; scale=nothing) -> Bool

Return whether `a` and `b` are the same within [`_EQUIVALENCE`](@ref): of the larger of
them; or, where `scale` is given, of `scale` alone, the size of what they measure, such as
a stack's thickness or a time axis's column.
"""
function _equivalent(a::Real, b::Real; scale::Union{Real,Nothing}=nothing)
    # Relative to the larger is meant for values of a quantity with a true zero, such as a
    # power, an energy or a temperature in kelvin, where twice the value is twice as much.
    # A quantity without one, such as a temperature in °C, a difference or a margin, is
    # compared absolutely, in a scale of its own. Relative to the larger, two values near
    # zero are apart however close they are: 0 °C and 1e-9 °C differ, where 273.15 K and
    # 273.15 K plus 1e-9 K, the same two temperatures, do not. Nothing here knows which
    # quantity has a true zero: the caller picks the form.
    scale === nothing && return isapprox(a, b; rtol=_EQUIVALENCE)
    # Positions, heights and times, have no true zero either: in a scale they compare as
    # the drawing does, near zero as far from it. Relative to the larger, a time 1 ns after
    # 1000 s would be the same time, even in a window 1 ns wide.
    return isapprox(a, b; atol=_EQUIVALENCE * scale, rtol=0)
end
