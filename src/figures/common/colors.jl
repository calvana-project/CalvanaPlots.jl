# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# How a figure colours by value, free of any plotting library: the check of the colour
# given, the range the colours span, and the order categories take colours in.

"""
    _check_color(color)

Throw `ArgumentError` for a `color` that is a vector of anything but numbers: a vector
colours by value, one colour is given alone.
"""
function _check_color(color)
    color isa AbstractVector &&
        !(eltype(color) <: Real) &&
        throw(
            ArgumentError(
                "color is a vector of $(eltype(color)); expected numbers, " *
                "one per Tile or one per state, or a single colour",
            ),
        )
    return nothing
end

"""
    _color_kind(color) -> Symbol

Return how `color` colours a figure's *Tiles*: `:values` for a vector of numbers,
`:categories` for any other vector, `true` and `false` among them, `:one` for one colour.
"""
_color_kind(::AbstractVector{Bool}) = :categories
_color_kind(::AbstractVector{<:Real}) = :values
_color_kind(::AbstractVector) = :categories
_color_kind(_) = :one

"""
    _check_categories(categories::AbstractVector, counts)

Throw `DimensionMismatch` for `categories` with not one per *Tile* of the chip.
"""
function _check_categories(categories::AbstractVector, counts::NamedTuple)
    length(categories) == counts.ntiles && return nothing
    return throw(
        DimensionMismatch(
            "$(length(categories)) categories for a chip of $(counts.ntiles) Tiles; " *
            "expected one per Tile, `nothing` for a Tile in none",
        ),
    )
end

"""
    _check_tile_color(color, counts)

Throw the error `color` would raise when its *Tiles* are coloured, so that a wrong value
fails in the call that gave it: `DimensionMismatch` for values with not one per *Tile* nor
one per state, and for categories with not one per *Tile*. `counts` is what
[`_tile_counts`](@ref) returns.
"""
function _check_tile_color(color, counts::NamedTuple)
    kind = _color_kind(color)
    kind === :values && _tile_values(color, counts)
    kind === :categories && _check_categories(color, counts)
    return nothing
end

"""
    _color_range(span::NamedTuple, colorrange, quantity, relative) -> Tuple{Float64,Float64}
    _color_range(values, colorrange, quantity, relative) -> Tuple{Float64,Float64}

Return the range colours span over `span`, the lowest and the highest value as
[`_value_span`](@ref) gives them, such as that of several plots linked, or over `values`,
any collection of numbers, its finite values' span; the first that applies of:

- `colorrange`, where it is not `nothing`;
- the span, where `relative` is set, or the style gives `quantity` no fixed range; widened
  to be symmetric about the quantity's centre, where the style gives it one, as it does a
  difference or a margin;
- the fixed range the style gives `quantity`, a [`Quantity`](@ref), converted into the unit
  the quantity is shown in.

A range from values with no finite value is `(0, 1)`, and one of a single value `v` is
`(v, v + 1)`, so that every value takes the colour at the low end; with a centre `c`, they
are `(c - 1, c + 1)`.
"""
function _color_range(
    span::@NamedTuple{low::Float64, high::Float64},
    colorrange,
    quantity::Union{Quantity,Nothing},
    relative::Bool,
)
    colorrange === nothing || return (Float64(colorrange[1]), Float64(colorrange[2]))
    look = _look(quantity)
    fixed = look.range
    relative || fixed === nothing || return _shown_range(fixed, quantity)
    return _spanned_range(span.low, span.high, look.centre)
end
function _color_range(values, colorrange, quantity, relative::Bool)
    return _color_range(_value_span(values), colorrange, quantity, relative)
end

"""
    _value_span(values) -> @NamedTuple{low::Float64, high::Float64}

Return the lowest and the highest of the finite `values`, and `low > high`, `(Inf, -Inf)`,
where none is finite.
"""
function _value_span(values)
    low, high = Inf, -Inf
    for value in values
        isfinite(value) || continue
        low, high = min(low, Float64(value)), max(high, Float64(value))
    end
    return (; low, high)
end

"""
    _joined_span(spans) -> @NamedTuple{low::Float64, high::Float64}

Return the span of every span in `spans`, each as [`_value_span`](@ref) returns it: the
lowest `low` and the highest `high`; `(Inf, -Inf)` for none.
"""
function _joined_span(spans)
    low = minimum(span -> span.low, spans; init=Inf)
    high = maximum(span -> span.high, spans; init=(-Inf))
    return (; low, high)
end

"""
    _shown_range(range, quantity) -> Tuple{Float64,Float64}

Return `range`, given in the unit the engine gives `quantity` in, in the unit `quantity` is
shown in, as [`_from_engine`](@ref) converts it, low end first; for plain numbers,
`quantity` `nothing`, as it is given.
"""
_shown_range(range, ::Nothing) = (Float64(range[1]), Float64(range[2]))
function _shown_range(range, quantity::Quantity)
    (; factor, offset) = _from_engine(quantity.name, quantity.unit)
    ends = factor .* range .+ offset
    return (Float64(minimum(ends)), Float64(maximum(ends)))
end

"""
    _spanned_range(low, high, centre) -> Tuple{Float64,Float64}

Return the colour range of values from `low` to `high`, symmetric about `centre` where it is
not `nothing`; `low > high` means no value.
"""
function _spanned_range(low, high, ::Nothing)
    low > high && return (0.0, 1.0)
    return low == high ? (low, low + 1) : (low, high)
end
function _spanned_range(low, high, centre::Real)
    reach = low > high ? 0.0 : max(abs(low - centre), abs(high - centre))
    reach = reach == 0 ? 1.0 : reach
    return (centre - reach, centre + reach)
end

"""
    _category_order(categories::AbstractVector, order)
        -> @NamedTuple{names::Vector{String}, indices::Vector{Int}}

Return the names of the categories in `categories`, one per *Tile*, `nothing` for a *Tile*
in none, in the order they take colours, and each *Tile*'s position in that order, `0` for
none. The order is `order`'s, a vector of categories, where it is not `nothing`, followed by
any category it leaves out; and sorted by name otherwise, so that the same names take the
same colours on every figure. Every figure that colours by category takes its order here.
"""
function _category_order(categories::AbstractVector, order)
    present = String[_category_name(c) for c in categories if c !== nothing]
    names = if order === nothing
        sort!(unique(present))
    else
        given = unique(String[_category_name(c) for c in order])
        [given; sort!(setdiff(unique(present), given))]
    end
    position = Dict(name => k for (k, name) in enumerate(names))
    indices = [c === nothing ? 0 : position[_category_name(c)] for c in categories]
    return (; names, indices)
end

"""
    _category_name(category) -> String

Return the name a category is shown by: a domain's own name, `VDD`, and anything else as
text, `1` for the number 1.
"""
_category_name(category::AbstractTypedSymbol) = string(category.name)
_category_name(category) = string(category)
