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
    _value_text(value::Real, quantity, precision::Symbol=:short; unit) -> String

Return `value` written as a figure writes it at `precision`: with the digits of `quantity`
at that precision, as [`_digits`](@ref) gives them, then a space and `unit`, the unit
`quantity` is shown in where it is a [`Quantity`](@ref) and none for plain numbers,
`nothing`: `85 °C`. `quantity` may also be a unit's name alone, such as `"mm"`, for a value
of no quantity, written with the digits of plain numbers. An empty unit adds no space.
"""
function _value_text(
    value::Real,
    quantity::Union{Quantity,Nothing},
    precision::Symbol=:short;
    unit=_shown_unit(quantity),
)
    return _joined_unit(_number_text(value, _digits(quantity, precision)), unit)
end
function _value_text(value::Real, unit::AbstractString, precision::Symbol=:short)
    return _value_text(value, nothing, precision; unit)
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

Return `a` and `b` written as [`_value_text`](@ref) writes them, with `digits`, or with as
many more significant digits or decimals as it takes for two values that differ to be
written apart, up to 17 more, past which any two `Float64`s are told apart: `100 W` and
`100.4 W`, not both `100 W`. Equal values are written with `digits`.
"""
function _distinct_value_texts(
    a::Real,
    b::Real,
    quantity::Union{Quantity,Nothing},
    precision::Symbol=:short;
    digits::NamedTuple=_digits(quantity, precision),
)
    base = digits
    unit = _shown_unit(quantity)
    for extra in 0:17
        digits = map(n -> n + extra, base)
        written = (_number_text(a, digits), _number_text(b, digits))
        (a == b || written[1] != written[2]) &&
            return (_joined_unit(written[1], unit), _joined_unit(written[2], unit))
    end
    return (_joined_unit(string(a), unit), _joined_unit(string(b), unit))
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
