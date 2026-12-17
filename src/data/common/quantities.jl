# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The quantities a figure's values can be, free of any plotting library: how each is named
# and labelled, the unit it is shown in, and the system of units a figure works in. The
# unit the engine gives each in, and every conversion from it, are `engine_units.jl`'s; how
# each looks is the style's.

"""
    Quantity(name::Symbol; label, unit, additive=false, worse=:none)

A quantity a figure's values can be: its name, how it is labelled, the unit it is shown in,
and how its values combine. A caller reads its fields:

- `name`, a `Symbol`, as a metric of [`chipviewer`](@ref) is named: `:temperature`.
- `label` and `unit`, which label an axis or a colour bar, `"Temperature"` and `"°C"`,
  and a value written as text, `85 °C`. Left out, `label` is the name written out, `"Heat
  flux"` for `:heat_flux`; `unit` is the unit the engine gives the quantity in, `"W"` for
  `:power`, and none, `""`, for a quantity the engine does not give.
- `additive`, whether the values of several *Tiles* add up to the value of the group they
  form. A block's power is the sum of its *Tiles*' powers, so power is additive; a block's
  temperature is not the sum of its *Tiles*' temperatures, so temperature is not. Left out,
  `false`.
- `worse`, which way a value is worse: `:higher`, as for a temperature, where hotter is
  worse; `:lower`, as for a margin to a limit, where less room is worse; or `:none`, where
  neither is, as for a frequency. Left out, `:none`.

A quantity is shown as the call that builds it, with every keyword written, so that its
`repr` reads back as the same quantity.

# Units

A figure works in one system of units, in and out, which its `units` keyword names:
`:plot`, the default, shows a quantity in `unit`, and `:engine` in the unit the engine
gives it in. Every number a caller gives the figure of a quantity, values, limits, ranges
and distances alike, is in that unit, and so is every number the figure keeps on its plot.
A figure reading a run converts the engine's values into that unit. A figure drawn into an
axis that holds plots already, by its `!` form, takes their units where `units` is left
out.

A quantity the engine gives, by its name, is shown in the engine's unit or in one the
package converts it into:

| Name | The engine's unit | Also shown in |
|---|---|---|
| `:temperature` | K | °C, °F |
| `:power` | W | |
| `:power_density`, `:heat_flux` | W/m² | W/mm² |
| `:energy` | J | |

A quantity of any other name is shown in any unit, its values given in it.

# How figures use `additive` and `worse`

A figure that combines a group's values into one, such as [`groupplot`](@ref) drawing a
group as one line, and given no `reduction` of its own, takes:

- their **sum**, where the quantity is additive;
- their **worst**, the highest where higher is worse and the lowest where lower is worse,
  where it is not;
- their **mean**, where it is neither additive nor has a way that is worse.

Note that leaving both out is not neutral for a quantity that has a way that is worse: the
figure then averages the group, and a single *Tile* past a limit is hidden in the mean. Give
`worse` whenever higher or lower values matter.

# Look

How a quantity looks, its colour range and colormap and the digits its values are written
with, is set for every figure at once by the package's style, by the quantity's name,
whatever unit the quantity is shown in: a quantity named `:temperature` and shown in °F
spans the standard temperatures, 32 to 248 °F. A quantity of a name the style does not know
takes its colour range from the values.

The standard quantities are [`TEMPERATURE`](@ref), [`POWER`](@ref),
[`POWER_DENSITY`](@ref), [`HEAT_FLUX`](@ref), [`TEMPERATURE_DIFFERENCE`](@ref),
[`MARGIN`](@ref) and [`ENERGY`](@ref). Another is made with the constructor, and is given to
a figure wherever a quantity is taken.

# Errors

Throws `ArgumentError` for a `worse` that is not `:higher`, `:lower` or `:none`, and for a
`unit` a quantity the engine gives is neither given in nor converted into, as the table
above says.

# Examples
```jldoctest
julia> using CalvanaPlots; using CalvanaPlots: Quantity

julia> slack = Quantity(:slack; unit="ns", worse=:lower)
Quantity(:slack; label="Slack", unit="ns", additive=false, worse=:lower)

julia> values = [3.0 2.0; 1.0 4.0];  # two paths of one group, two times, in ns

julia> groupplot([0.0, 1.0], values; groups=[1, 1], quantity=slack).plot.values[]
1×2 Matrix{Float64}:
 1.0  2.0

julia> Quantity(:power; worse=:higher).unit  # the engine's unit, left out
"W"

julia> Quantity(:temperature; unit="degC")
ERROR: ArgumentError: unit is "degC"; the engine gives temperature in "K", and a figure
[...]
```
"""
struct Quantity
    "The quantity's name, as a metric is named."
    name::Symbol
    "The label of an axis or a colour bar showing it."
    label::String
    "The unit it is shown in by a figure working in the plot's units."
    unit::String
    "Whether a group's values add up, so that a group's value is their sum."
    additive::Bool
    "Which way a value is worse: `:higher`, `:lower`, or `:none`."
    worse::Symbol

    # Validates what no quantity may be built without: a `worse` outside the three would
    # silently mean no direction, and a unit the engine's values cannot be converted into
    # would fail only once a figure reads a run. Inner and with keywords only, so that no
    # positional form of five unnamed values exists.
    function Quantity(
        name::Symbol;
        label::AbstractString=_written_name(name),
        unit::AbstractString=_engine_unit(name, ""),
        additive::Bool=false,
        worse::Symbol=:none,
    )
        worse in (:higher, :lower, :none) || throw(
            ArgumentError("worse is $(repr(worse)); expected :higher, :lower or :none")
        )
        _check_shown_unit(name, unit)
        return new(name, label, unit, additive, worse)
    end
end

# Shown as the keyword call that builds it, every keyword written: the struct's default
# would write the five fields as a positional call, which no constructor takes, and a
# keyword left out would read back with whatever its default is at that time.
function Base.show(io::IO, quantity::Quantity)
    (; name, label, unit, additive, worse) = quantity
    show(io, Quantity)
    print(io, "(")
    show(io, name)
    print(io, "; label=")
    show(io, label)
    print(io, ", unit=")
    show(io, unit)
    print(io, ", additive=", additive, ", worse=")
    show(io, worse)
    print(io, ")")
    return nothing
end

"""
    _written_name(name::Symbol) -> String

Return `name` written out as a label: its underscores spaces and its first letter a
capital, `"Heat flux"` for `:heat_flux`.
"""
_written_name(name::Symbol) = uppercasefirst(replace(string(name), '_' => ' '))

"""
    TEMPERATURE

The standard [`Quantity`](@ref) of temperature: the engine gives it in kelvin, and a figure
shows it in °C, or in K in the engine's units. Its colours span a fixed range, 0 to
120 °C, whatever the values, so that two figures of it compare.

# Examples
```jldoctest
julia> using CalvanaPlots: TEMPERATURE

julia> (TEMPERATURE.label, TEMPERATURE.unit)
("Temperature", "°C")
```
"""
const TEMPERATURE = Quantity(:temperature; label="Temperature", unit="°C", worse=:higher)

"""
    POWER

The standard [`Quantity`](@ref) of power: given and shown in watts. Its colours span the
range of the values.

# Examples
```jldoctest
julia> using CalvanaPlots: POWER

julia> (POWER.label, POWER.unit)
("Power", "W")
```
"""
const POWER = Quantity(:power; label="Power", unit="W", additive=true, worse=:higher)

"""
    POWER_DENSITY

The standard [`Quantity`](@ref) of power density, the power made per area: the engine
gives it in W/m², and a figure shows it in W/mm², or in W/m² in the engine's units.

# Examples
```jldoctest
julia> using CalvanaPlots: POWER_DENSITY

julia> (POWER_DENSITY.label, POWER_DENSITY.unit)
("Power density", "W/mm²")
```
"""
const POWER_DENSITY = Quantity(
    :power_density; label="Power density", unit="W/mm²", worse=:higher
)

"""
    HEAT_FLUX

The standard [`Quantity`](@ref) of heat flux, the heat crossing a face per area: given in
W/m² and shown in W/mm², or in W/m² in the engine's units, as [`POWER_DENSITY`](@ref) is,
and coloured apart from it.

# Examples
```jldoctest
julia> using CalvanaPlots: HEAT_FLUX, POWER_DENSITY

julia> (HEAT_FLUX.unit, HEAT_FLUX.unit == POWER_DENSITY.unit)
("W/mm²", true)
```
"""
const HEAT_FLUX = Quantity(:heat_flux; label="Heat flux", unit="W/mm²", worse=:higher)

"""
    TEMPERATURE_DIFFERENCE

The standard [`Quantity`](@ref) of a difference of temperatures, such as one run's minus
another's: given and shown in kelvin, with no offset, since a difference is the same in K
and in °C. Its colours are kept symmetric about zero.

# Examples
```jldoctest
julia> using CalvanaPlots: TEMPERATURE_DIFFERENCE

julia> (TEMPERATURE_DIFFERENCE.unit, TEMPERATURE_DIFFERENCE.worse)
("K", :higher)
```
"""
const TEMPERATURE_DIFFERENCE = Quantity(
    :temperature_difference; label="Temperature difference", unit="K", worse=:higher
)

"""
    MARGIN

The standard [`Quantity`](@ref) of a margin to a limit, the room left below it: given and
shown in kelvin, positive below the limit and negative over it. Its colours are kept
symmetric about zero.

# Examples
```jldoctest
julia> using CalvanaPlots: MARGIN

julia> (MARGIN.label, MARGIN.unit)
("Margin", "K")
```
"""
const MARGIN = Quantity(:margin; label="Margin", unit="K", worse=:lower)

"""
    ENERGY

The standard [`Quantity`](@ref) of energy: given and shown in joules. Its colours span the
range of the values.

# Examples
```jldoctest
julia> using CalvanaPlots: ENERGY

julia> (ENERGY.label, ENERGY.unit)
("Energy", "J")
```
"""
const ENERGY = Quantity(:energy; label="Energy", unit="J", additive=true, worse=:higher)

"""
    _STANDARD_QUANTITIES

The standard quantities, which a metric named like one of them is taken to be.
"""
const _STANDARD_QUANTITIES = (
    TEMPERATURE, POWER, POWER_DENSITY, HEAT_FLUX, TEMPERATURE_DIFFERENCE, MARGIN, ENERGY
)

"""
    _check_quantity(quantity, keyword::Symbol=:quantity)

Throw `ArgumentError` for a `quantity` that is neither a [`Quantity`](@ref) nor `nothing`,
which names none, naming it by `keyword`, the keyword it was given as, such as
`level_quantity`.
"""
function _check_quantity(quantity, keyword::Symbol=:quantity)
    (quantity === nothing || quantity isa Quantity) && return nothing
    return throw(
        ArgumentError(
            "$keyword is $(repr(quantity)); expected a Quantity, such as " *
            "CalvanaPlots.TEMPERATURE, or nothing",
        ),
    )
end

"""
    _LENGTH

The quantity of a length, such as a *Layer*'s thickness, shown in metres: the engine gives
it in the unit of the chip's documents, whose size in metres the chip's `metres_per_unit`
gives.
"""
const _LENGTH = Quantity(:length; label="Length", unit="m")

"""
    _length_quantity(metres_per_unit) -> Quantity

Return the quantity a length of a chip is shown as: [`_LENGTH`](@ref), in metres, where
`metres_per_unit`, the size of the chip's unit in metres, is known; and where it is
`nothing`, a length in the chip's own unit, which has no name.
"""
_length_quantity(::Nothing) = _in_units(_LENGTH, :engine)
_length_quantity(::Real) = _LENGTH

"""
    _to_shown_unit!(values::AbstractVector{Float64}, quantity) -> values
    _to_shown_unit!(values::AbstractVector{Float64}, conversion::NamedTuple) -> values

Convert `values`, given in the unit the engine gives `quantity` in, into the unit it is
shown in, in place, as [`_from_engine`](@ref) converts them, and return them; `quantity`
`nothing` leaves them as they are. Given a quantity as [`_in_units`](@ref) returns it, the
unit is that of the figure's system. Given `conversion`, the factor and the offset
`_from_engine` returns, it converts by them, so that a caller converting many vectors
looks them up once.
"""
_to_shown_unit!(values::AbstractVector{Float64}, ::Nothing) = values
function _to_shown_unit!(values::AbstractVector{Float64}, quantity::Quantity)
    return _to_shown_unit!(values, _from_engine(quantity.name, quantity.unit))
end
function _to_shown_unit!(values::AbstractVector{Float64}, conversion::NamedTuple)
    (; factor, offset) = conversion
    return values .= factor .* values .+ offset
end

"""
    _UNIT_SYSTEMS

The systems of units a figure works in: `:plot`, each quantity in its `unit`, and
`:engine`, each in the unit the engine gives it in.
"""
const _UNIT_SYSTEMS = (:plot, :engine)
# `:engine` names where a figure's numbers come from today, the engine, which gives each
# quantity in one unit. Once the family has one system of units, a number may arrive in any
# unit, a limit typed in °F beside the engine's K, and `:engine` probably becomes `:input`,
# the units the numbers are given in.

"""
    _check_units(units)

Throw `ArgumentError` for `units` that is not one of [`_UNIT_SYSTEMS`](@ref).
"""
function _check_units(units)
    units in _UNIT_SYSTEMS && return nothing
    return throw(ArgumentError("units is $(repr(units)); expected :plot or :engine"))
end

"""
    _in_units(quantity, units) -> Union{Quantity,Nothing}

Return `quantity` as a figure working in `units` shows it: as it is for `:plot`; for
`:engine`, shown in the unit the engine gives it in, so that a value read from the engine
is shown as it is. Plain numbers, `nothing`, stay `nothing`. Throws as
[`_check_units`](@ref) does.
"""
function _in_units(quantity::Quantity, units)
    _check_units(units)
    units === :plot && return quantity
    (; name, label, unit, additive, worse) = quantity
    return Quantity(name; label, unit=_engine_unit(name, unit), additive, worse)
end
_in_units(::Nothing, units) = (_check_units(units); nothing)

"""
    _difference_unit(quantity) -> String

Return the unit a difference of two values of `quantity` is written in: its unit, but for a
unit offset from the engine's and of the same size, whose difference is in the engine's
unit, K for a temperature in °C; none for plain numbers, `nothing`.
"""
_difference_unit(::Nothing) = ""
function _difference_unit(quantity::Quantity)
    (; unit, factor, offset) = _from_engine(quantity.name, quantity.unit)
    return factor == 1 && offset != 0 ? unit : quantity.unit
end

"""
    _difference_quantity(quantity) -> Union{Quantity,Nothing}

Return the quantity a difference of two values of `quantity` is, in the unit
[`_difference_unit`](@ref) gives, so that it is written with that quantity's look: a
temperature's is a [`TEMPERATURE_DIFFERENCE`](@ref), any other quantity's is that quantity;
none for plain numbers, `nothing`.
"""
_difference_quantity(::Nothing) = nothing
function _difference_quantity(quantity::Quantity)
    # A difference of temperatures is a quantity of its own, written as a difference, 2.6 K
    # and not 3 °C; a difference of powers is a power.
    kind = quantity.name === :temperature ? TEMPERATURE_DIFFERENCE : quantity
    (; name, label, additive, worse) = kind
    return Quantity(name; label, unit=_difference_unit(quantity), additive, worse)
end

"""
    _standard_quantity(name) -> Union{Quantity,Nothing}

Return the standard quantity named `name`, and `nothing` where none is.
"""
function _standard_quantity(name)
    index = findfirst(quantity -> quantity.name === name, _STANDARD_QUANTITIES)
    return index === nothing ? nothing : _STANDARD_QUANTITIES[index]
end

"""
    _worse(quantity) -> Symbol

Return which way a value of `quantity` is worse: its `worse`, `:higher`, `:lower` or
`:none`; and `:none` for plain numbers, `nothing`. A figure that needs a side, such as the
side of a limit a value is past, takes `:none` as it says.
"""
_worse(quantity::Quantity) = quantity.worse
_worse(::Nothing) = :none

"""
    _default_reduction(quantity) -> Function

Return how a group's values of `quantity` become one where no `reduction` is given: their
sum where they add up, their worst where a way is worse, and their mean otherwise and for
plain numbers, `nothing`.
"""
function _default_reduction(quantity::Quantity)
    quantity.additive && return sum
    worse = _worse(quantity)
    worse === :higher && return maximum
    worse === :lower && return minimum
    return mean
end
_default_reduction(::Nothing) = mean

"""
    _axis_label(quantity) -> String

Return the title of an axis showing `quantity`, its label and unit, `Temperature (°C)`, or
its label alone where it has no unit; an empty title for plain numbers, `nothing`.
"""
function _axis_label(quantity::Quantity)
    return isempty(quantity.unit) ? quantity.label : "$(quantity.label) ($(quantity.unit))"
end
_axis_label(::Nothing) = ""
