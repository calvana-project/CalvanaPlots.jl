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
a stack's thickness or a time axis's column, so that positions near zero, or far from it in
a narrow window, compare as the drawing does.
"""
function _equivalent(a::Real, b::Real; scale::Union{Real,Nothing}=nothing)
    scale === nothing && return isapprox(a, b; rtol=_EQUIVALENCE)
    return isapprox(a, b; atol=_EQUIVALENCE * scale, rtol=0)
end
