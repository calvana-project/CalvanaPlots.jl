# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# Where the stack seen from the side draws each Layer, each Interface and each Layer held at
# a fixed temperature, free of any plotting library.

"""
    _SECTION_HEIGHTS

The heights a section draws its *Layers* at: `:equal`, every *Layer* as high as the next;
`:thickness`, each as thick as it is.
"""
const _SECTION_HEIGHTS = (:equal, :thickness)

"""
    _section_levels(stack::AbstractVector{LayerGeometry}, heights)
        -> @NamedTuple{bands::Vector{@NamedTuple{bottom::Float64, top::Float64}},
                       held::Vector{Float64}, low::Float64, high::Float64}

Return where a section draws each *Layer* of `stack`, by position: `bands`, the drawn bottom
and top of each *Layer* not held at a fixed temperature, `NaN` for a held one; `held`, the
height of the line each held *Layer* is drawn as, beyond the end of the stack it meets,
`NaN`
for the others and for all where no *Layer* is left that is not held; and `low` and `high`,
the heights the drawing spans, a little beyond the stack and its held lines, room for a
held line left only at an end that has one. `heights` is `:equal` or `:thickness`.

The *Layers* are placed as the 3D view places them at its thickness slider's two ends, held
*Layers* left out, so that they take no height: a *Layer* rests on the one whose top face
is at its bottom face, and two *Layers* side by side share a bottom.

Throws `ArgumentError` for `heights` not among those above.
"""
function _section_levels(stack::AbstractVector{LayerGeometry}, heights)
    heights in _SECTION_HEIGHTS ||
        throw(ArgumentError("heights is $(repr(heights)); expected :equal or :thickness"))
    solid = findall(geometry -> !geometry.fixed, stack)
    drawn = _drawn_levels(stack[solid], heights === :equal ? 1.0 : 0.0, 0.0)
    bands = fill((; bottom=NaN, top=NaN), length(stack))
    for (k, level) in zip(solid, drawn)
        bands[k] = (; level.bottom, top=level.bottom + level.thickness)
    end
    isempty(solid) && return (; bands, held=fill(NaN, length(stack)), low=0.0, high=1.0)
    low = minimum(k -> bands[k].bottom, solid)
    high = maximum(k -> bands[k].top, solid)
    # The held lines stand clear of the stack, so that their names and the names of the
    # Interfaces on the faces they meet do not overlap.
    pad = 0.12 * (high - low)
    true_top = maximum(k -> stack[k].bottom + stack[k].thickness, solid)
    atol = sqrt(eps(Float64)) * max(1.0, abs(true_top))
    # Only a held Layer at an end of the stack is placed well, one at each end. Two cases are
    # drawn wrong, and are left until a chip has one:
    # - a held Layer between two Layers that are not held is drawn below the whole stack,
    #   since its bottom is under the stack's top; and the Layer resting on it, which rests
    #   on no band, keeps its true bottom, so the bands leave a gap where it was;
    # - two held Layers at one end, such as two airs above the stack, are drawn on the same
    #   line, their names written over each other.
    # Missing: a place for a held Layer between two bands, which takes no height and draws
    # its line on the face between them; and an order for several held Layers at one end,
    # one line beyond the other.
    held = fill(NaN, length(stack))
    for (k, geometry) in pairs(stack)
        geometry.fixed || continue
        held[k] = geometry.bottom >= true_top - atol ? high + pad : low - pad
    end
    edge = 0.03 * (high - low)
    below = any(<(low), filter(!isnan, held)) ? pad : 0.0
    above = any(>(high), filter(!isnan, held)) ? pad : 0.0
    return (; bands, held, low=low - below - edge, high=high + above + edge)
end

"""
    _interface_heights(interfaces, levels) -> Vector{Float64}

Return the height each of `interfaces` is drawn at, by position: the drawn face between the
two *Layers* it joins, the top of the lower where it is not held at a fixed temperature, the
bottom of the upper otherwise; `NaN` where both are held. `interfaces` holds each one's
`lower` and `upper` *Layer*, by position in the stack; `levels` is what
[`_section_levels`](@ref) returns.
"""
function _interface_heights(interfaces, levels::NamedTuple)
    return map(interfaces) do (; lower, upper)
        top = levels.bands[lower].top
        return isnan(top) ? levels.bands[upper].bottom : top
    end
end

"""
    _chip_interfaces(chip::CompiledChip)
        -> Vector{@NamedTuple{lower::Int, upper::Int, thickness::Float64}}

Return each *Interface* of `chip`: the codes of the *Layers* it joins, the lower first, and
its thickness, in the documents' unit of length.
"""
function _chip_interfaces(chip::CompiledChip)
    found = @NamedTuple{lower::Int, upper::Int, thickness::Float64}[]
    count = nlayers(chip)
    for lower in 1:count, upper in (lower + 1):count
        film = interface(chip, lower, upper)
        film === nothing || push!(found, (; lower, upper, film.thickness))
    end
    return found
end

"""
    _section_xrange(profiles) -> Tuple{Float64,Float64}

Return the values a section's horizontal axis spans: those of `profiles`, each a name paired
with one value per *Layer*, with a margin on the left and a wider one on the right, where
the *Layers*' names are written; `(0, 1)` where no value is finite.
"""
function _section_xrange(profiles)
    low, high = Inf, -Inf
    for (_, values) in profiles, value in values
        isfinite(value) || continue
        low, high = min(low, value), max(high, value)
    end
    isfinite(low) || return (0.0, 1.0)
    span = high > low ? high - low : max(1.0, abs(high))
    return (low - 0.1 * span, high + 0.6 * span)
end

"""
    _difference_unit(quantity) -> String

Return the unit a difference of `quantity`'s shown values is written in: `K` for a
temperature shown in degrees of a kelvin's size, as °C or K are; the unit it is shown in
otherwise; none for plain numbers.
"""
_difference_unit(::Nothing) = ""
function _difference_unit(quantity::Quantity)
    return quantity.name === :temperature && quantity.scale == 1 ? "K" : quantity.unit
end

"""
    _short_number(value::Real) -> String

Return `value` to three significant digits, written without a trailing `.0`.
"""
function _short_number(value::Real)
    rounded = round(value; sigdigits=3)
    # Past an Int's range a whole number is written as a float, 1.0e19, not converted.
    whole = isinteger(rounded) && abs(rounded) < typemax(Int)
    return whole ? string(Int(rounded)) : string(rounded)
end
