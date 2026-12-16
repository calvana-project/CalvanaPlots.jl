# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The units a figure shows a value in, picked from the values, free of any plotting library.

"""
    _SI_PREFIXES

The SI prefixes a unit is shown with, from the smallest, each with its factor.
"""
const _SI_PREFIXES = (("n", 1e-9), ("µ", 1e-6), ("m", 1e-3), ("", 1.0), ("k", 1e3))

"""
    _si_unit(largest::Real, base::AbstractString)
        -> @NamedTuple{unit::String, factor::Float64}

Return the unit, `base` with an SI prefix from nano to kilo, that shows `largest`, the
largest magnitude among the values, as a number from 1 to 1000, and the factor a value is
divided by to be shown in it. Below a nano unit the prefix is nano, above a thousand units
kilo, and a `largest` of zero, or not finite, takes `base` alone.
"""
function _si_unit(largest::Real, base::AbstractString)
    magnitude = abs(largest)
    (iszero(magnitude) || !isfinite(magnitude)) && return (; unit=String(base), factor=1.0)
    prefix, factor = first(_SI_PREFIXES)
    for (candidate, candidate_factor) in _SI_PREFIXES
        magnitude >= candidate_factor || break
        prefix, factor = candidate, candidate_factor
    end
    return (; unit=prefix * base, factor)
end

"""
    _time_unit(longest::Real) -> @NamedTuple{unit::String, factor::Float64}

Return the unit that shows a time of `longest` seconds readably, and the factor, in seconds,
a time is divided by to be shown in it: ns to s, as [`_si_unit`](@ref) picks them, below a
minute; `min` from a minute; `h` from an hour.
"""
function _time_unit(longest::Real)
    longest >= 3600 && return (; unit="h", factor=3600.0)
    longest >= 60 && return (; unit="min", factor=60.0)
    return _si_unit(longest, "s")
end

"""
    _TIME_UNITS

The units a time axis can be in, by name, each with its length in seconds.
"""
const _TIME_UNITS = (
    "ns" => 1e-9, "µs" => 1e-6, "ms" => 1e-3, "s" => 1.0, "min" => 60.0, "h" => 3600.0
)

"""
    _named_time_unit(name::AbstractString) -> @NamedTuple{unit::String, factor::Float64}

Return the time unit named `name`, one of [`_TIME_UNITS`](@ref), and its length in seconds.
Throws `ArgumentError`, listing the units known, for any other name.
"""
function _named_time_unit(name::AbstractString)
    for (unit, factor) in _TIME_UNITS
        unit == name && return (; unit, factor)
    end
    return throw(
        ArgumentError(
            "no time unit named $(repr(name)); expected one of " *
            join((repr(first(unit)) for unit in _TIME_UNITS), ", "),
        ),
    )
end

"""
    _short_number(value::Real; sigdigits=3) -> String

Return `value` to `sigdigits` significant digits, three where none are given, written
without a trailing `.0`.
"""
function _short_number(value::Real; sigdigits=3)
    rounded = round(value; sigdigits)
    # Past an Int's range a whole number is written as a float, 1.0e19, not converted.
    whole = isinteger(rounded) && abs(rounded) < typemax(Int)
    return whole ? string(Int(rounded)) : string(rounded)
end

"""
    _distinct_numbers(a::Real, b::Real) -> Tuple{String,String}

Return `a` and `b` written as [`_short_number`](@ref) writes them, to three significant
digits, or to as many more as it takes for two values that differ to be written apart, up
to the 17 that tell any two `Float64`s apart: `100` and `100.4` are written `100` and
`100.4`, not both `100`.
"""
function _distinct_numbers(a::Real, b::Real)
    for digits in 3:17
        written = (_short_number(a; sigdigits=digits), _short_number(b; sigdigits=digits))
        (a == b || written[1] != written[2]) && return written
    end
    return (string(a), string(b))
end
