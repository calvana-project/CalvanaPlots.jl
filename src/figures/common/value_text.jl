# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# How a figure writes a value as text, free of any plotting library: the digits, from the
# style, at a precision, and the unit, joined to the number in one way.

"""
    _PRECISIONS

The precisions a value is written at: `:short`, beside a mark on a figure; `:nominal`; and
`:long`, where a reader asks for the value, as on hovering a mark.
"""
const _PRECISIONS = (:short, :nominal, :long)

"""
    _digits(quantity, precision::Symbol) -> NamedTuple
    _digits(look::NamedTuple, precision::Symbol) -> NamedTuple

Return the digits a value of `quantity` is written with at `precision`, one of
[`_PRECISIONS`](@ref): `(; sigdigits=n)`, `n` significant digits, or `(; digits=n)`, `n`
decimals. A quantity whose `look` in the style gives `digits` takes its own; any other, and
plain numbers, `nothing`, take the style's `value_digits`.
"""
_digits(quantity, precision::Symbol) = _digits(_look(quantity), precision)
function _digits(look::NamedTuple, precision::Symbol)
    return getproperty(get(look, :digits, _STYLE.value_digits), precision)
end

"""
    _number_text(value::Real, digits::NamedTuple) -> String

Return `value` written with `digits`, as [`_digits`](@ref) gives them:

- to `n` significant digits, `(; sigdigits=n)`, with no trailing `.0`, `85` and `21.3`; a
  number too small or too large to write plainly in them as Julia writes it, `1.23e-5`;
- to `n` decimals, `(; digits=n)`, every one written, `85.0` at one decimal, and no
  decimal point at none, `85`.

A value that rounds to zero is written without a sign: `0`, not `-0`.
"""
function _number_text(value::Real, digits::NamedTuple)
    rounded = round(Float64(value); digits...)
    # A value that rounds to zero loses its sign: -0.04 at one decimal is 0.0, not -0.0.
    iszero(rounded) && (rounded = 0.0)
    haskey(digits, :digits) &&
        return Printf.@sprintf("%.*f", max(digits.digits, 0), rounded)
    # Past an Int's range a whole number is written as a float, 1.0e19, not converted.
    whole = isinteger(rounded) && abs(rounded) < typemax(Int)
    return whole ? string(Int(rounded)) : string(rounded)
end

"""
    _value_text(value::Real, quantity, precision::Symbol=:short; unit, digits) -> String

Return `value` written as a figure writes it at `precision`: a number with `digits`, then a
space and `unit`, `85 °C`.

- `unit` is the unit `quantity` is shown in where it is a [`Quantity`](@ref), and none for
  plain numbers, `nothing`; an empty unit adds no space.
- `digits` are those of `quantity` at `precision`, as [`_digits`](@ref) gives them.
- A quantity whose look in the style is `prefixed` takes the SI prefix that reads best for
  `value` itself as written with `digits`, as [`_si_unit`](@ref) picks it: `86 mW`,
  `2.5 W`, and `1 W`, not `1000 mW`, for a value its digits round up to a thousand of its
  prefix. A value of no unit takes none.
"""
function _value_text(
    value::Real,
    quantity::Union{Quantity,Nothing},
    precision::Symbol=:short;
    unit::AbstractString=_shown_unit(quantity),
    digits::NamedTuple=_digits(quantity, precision),
)
    shown = _shown_number(value, quantity, unit, digits)
    return _joined_unit(_number_text(shown.number, digits), shown.unit)
end

"""
    _shown_number(value::Real, quantity, unit::AbstractString, digits::NamedTuple)
        -> @NamedTuple{number::Float64, unit::String}

Return the number [`_value_text`](@ref) writes for `value` and the unit it writes after
it: `value` in `unit`, or, for a quantity whose look is `prefixed` and a unit that is not
empty, in `unit` with the SI prefix [`_si_unit`](@ref) picks for `value` as written with
`digits`.
"""
function _shown_number(value::Real, quantity, unit::AbstractString, digits::NamedTuple)
    get(_look(quantity), :prefixed, false) && !isempty(unit) ||
        return (; number=Float64(value), unit=String(unit))
    prefixed = _si_unit(value, unit; digits)
    return (; number=value / prefixed.factor, prefixed.unit)
end

"""
    _shown_unit(quantity) -> String

Return the unit values of `quantity` are written with: its `unit`, and none for plain
numbers, `nothing`.
"""
_shown_unit(quantity::Quantity) = quantity.unit
_shown_unit(::Nothing) = ""

"""
    _joined_unit(number::AbstractString, unit::AbstractString) -> String

Return `number` followed by a space and `unit`, `85 °C`, or `number` alone where `unit` is
empty.
"""
function _joined_unit(number::AbstractString, unit::AbstractString)
    return isempty(unit) ? String(number) : "$number $unit"
end

"""
    _distinct_value_texts(a::Real, b::Real, quantity, precision::Symbol=:short;
                          digits=_digits(quantity, precision)) -> Tuple{String,String}

Return `a` and `b` written as [`_value_text`](@ref) writes them, each with its own prefix,
with `digits`, or with as many more significant digits or decimals as it takes for two
values that differ to be written apart: `100 W` and `100.4 W`, not both `100 W`.

- **At most [`_EQUIVALENT_DIGITS`](@ref), 8, significant digits**: two values written alike
  with them are written so, `1` and `1` for `1.0` and `1.00000002`.
- **Two values the same within [`_EQUIVALENCE`](@ref)**, equal ones included, are written
  alike, both as `a` is with `digits`.
- A value that is not finite is written with `digits`, as is the other.
"""
function _distinct_value_texts(
    a::Real,
    b::Real,
    quantity::Union{Quantity,Nothing},
    precision::Symbol=:short;
    digits::NamedTuple=_digits(quantity, precision),
)
    written(value, with) = _value_text(value, quantity; digits=with)
    if _equivalent(a, b)
        text = written(a, digits)
        return (text, text)
    end
    (isfinite(a) && isfinite(b)) || return (written(a, digits), written(b, digits))
    texts = (written(a, digits), written(b, digits))
    for more in _more_digits(a, b, quantity, digits)
        texts = (written(a, more), written(b, more))
        texts[1] != texts[2] && return texts
    end
    return texts
end

"""
    _more_digits(a::Real, b::Real, quantity, digits::NamedTuple) -> Vector{NamedTuple}

Return the digits [`_distinct_value_texts`](@ref) tries in turn to write `a` and `b`
apart, finite and not both zero: `digits`, then one more significant digit or decimal at a
time, up to [`_EQUIVALENT_DIGITS`](@ref) significant digits of the larger of the two as
written, or `digits` where it has as many already.
"""
function _more_digits(a::Real, b::Real, quantity, digits::NamedTuple)
    haskey(digits, :sigdigits) && return [
        (; sigdigits=n) for n in digits.sigdigits:max(digits.sigdigits, _EQUIVALENT_DIGITS)
    ]
    # Decimals: as many as give the larger number written that many significant digits.
    unit = _shown_unit(quantity)
    largest = maximum(abs(_shown_number(x, quantity, unit, digits).number) for x in (a, b))
    most = _EQUIVALENT_DIGITS - 1 - floor(Int, log10(largest))
    return [(; digits=n) for n in digits.digits:max(digits.digits, most)]
end

"""
    _tile_label(geometry::LayerGeometry, box::Integer, values, quantity) -> String

Return what hovering the `box`-th rectangle of `geometry` shows: its *Tile*'s number, its
*Layer*, its *Leaf*, and its value where `values`, one per *Tile*, is not `nothing`, named
by `quantity` where it is a [`Quantity`](@ref) and written at the long precision, as
[`_value_text`](@ref) writes it; `none` for a value that is not finite.
"""
function _tile_label(geometry::LayerGeometry, box::Integer, values, quantity)
    tile = geometry.tiles[box]
    leaf = something(geometry.leaves[box], "no Leaf")
    label = "Tile $tile, $(geometry.name)\n$leaf"
    values === nothing && return label
    value = values[tile]
    name = quantity === nothing ? "value" : quantity.label
    isfinite(value) || return label * "\n" * name * " none"
    return label * "\n" * name * " " * _value_text(value, quantity, :long)
end
