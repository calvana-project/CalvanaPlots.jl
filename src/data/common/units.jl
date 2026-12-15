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
    _short_number(value::Real) -> String

Return `value` to three significant digits, written without a trailing `.0`.
"""
function _short_number(value::Real)
    rounded = round(value; sigdigits=3)
    # Past an Int's range a whole number is written as a float, 1.0e19, not converted.
    whole = isinteger(rounded) && abs(rounded) < typemax(Int)
    return whole ? string(Int(rounded)) : string(rounded)
end
