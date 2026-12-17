# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The one seam every conversion of a value goes through, free of any plotting library: the
# unit the engine gives each quantity in today, and how a value in it becomes a value in the
# unit a figure shows. The engine has no system of units of its own yet: when the family
# has one, this file is replaced whole, and nothing else converts.

"""
    _ENGINE_UNITS

The unit the engine gives each quantity in today, by the quantity's name, and the units a
figure may show it in, each with the factor and the offset that take a value in the
engine's unit into it: `factor * value + offset`.

A length is given in the unit of the chip's documents, which has no name of its own
(`""`); its size in metres is the chip's `metres_per_unit`, so a length's factor into
metres is per metre of that unit.
"""
const _ENGINE_UNITS = Dict{
    Symbol,@NamedTuple{unit::String,into::Vector{Pair{String,NTuple{2,Float64}}}}
}(
    :temperature => (; unit="K", into=["°C" => (1.0, -273.15), "°F" => (1.8, -459.67)]),
    :power => (; unit="W", into=Pair{String,NTuple{2,Float64}}[]),
    :power_density => (; unit="W/m²", into=["W/mm²" => (1e-6, 0.0)]),
    :heat_flux => (; unit="W/m²", into=["W/mm²" => (1e-6, 0.0)]),
    :energy => (; unit="J", into=Pair{String,NTuple{2,Float64}}[]),
    :length => (; unit="", into=["m" => (1.0, 0.0)]),
)

"""
    _engine_unit(name::Symbol, unit::AbstractString) -> String

Return the unit the engine gives the quantity named `name` in, and `unit`, the unit it is
shown in, for a quantity the engine does not give, whose values a caller gives in the unit
they are shown in.
"""
function _engine_unit(name::Symbol, unit::AbstractString)
    entry = get(_ENGINE_UNITS, name, nothing)
    return entry === nothing ? String(unit) : entry.unit
end

"""
    _check_shown_unit(name::Symbol, unit::AbstractString)

Throw `ArgumentError` for a `unit` the quantity named `name` cannot be shown in: one that is
neither the unit the engine gives it in nor one [`_ENGINE_UNITS`](@ref) converts it into. A
quantity the engine does not give may be shown in any unit.
"""
function _check_shown_unit(name::Symbol, unit::AbstractString)
    entry = get(_ENGINE_UNITS, name, nothing)
    (entry === nothing || unit == entry.unit || any(==(unit) ∘ first, entry.into)) &&
        return nothing
    known = join(repr.([entry.unit; first.(entry.into)]), ", ", " or ")
    return throw(
        ArgumentError(
            "unit is $(repr(unit)); the engine gives $name in $(repr(entry.unit)), and " *
            "a figure shows it in $known",
        ),
    )
end

"""
    _from_engine(name::Symbol, unit::AbstractString; metres_per_unit=nothing)
        -> @NamedTuple{unit::String, factor::Float64, offset::Float64}

Return the unit the engine gives the quantity named `name` in, and the factor and the
offset that take a value in it into `unit`, the unit the quantity is shown in:
`factor * value + offset`, as [`_ENGINE_UNITS`](@ref) holds them.

- A quantity shown in the engine's unit, and one the engine does not give, whose values
  are given in the unit shown, take factor 1 and offset 0.
- A length takes `metres_per_unit`, the size of the chip's unit in metres, into its
  factor.

Throws `ArgumentError` as [`_check_shown_unit`](@ref) does, and for a length shown in
metres with `metres_per_unit` `nothing`.
"""
function _from_engine(name::Symbol, unit::AbstractString; metres_per_unit=nothing)
    _check_shown_unit(name, unit)
    entry = get(_ENGINE_UNITS, name, nothing)
    (entry === nothing || unit == entry.unit) &&
        return (; unit=_engine_unit(name, unit), factor=1.0, offset=0.0)
    factor, offset = last(entry.into[findfirst(==(unit) ∘ first, entry.into)])
    if name === :length
        # The package's own lengths, a map's and a section's, always come with the chip's
        # size of unit; only a caller's quantity named `:length`, whose values a figure
        # converts, arrives without it. The message speaks of that quantity.
        metres_per_unit === nothing && throw(
            ArgumentError(
                "quantity is a length in $(repr(unit)), named :length; a figure " *
                "converts a length into $(repr(unit)) from the unit of the chip it is " *
                "measured on, which is not known for a quantity's values; expected a " *
                "length in the chip's own unit, \"\"",
            ),
        )
        factor *= metres_per_unit
    end
    return (; unit=entry.unit, factor, offset)
end
