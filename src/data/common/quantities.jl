# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The quantities a figure's values can be, free of any plotting library: how each is named
# and labelled, and the unit it is shown in. How each looks is the style's.

"""
    Quantity(name, label, unit, scale, offset; engine_unit=unit, additive=false,
             worse=:none)

A quantity a figure's values can be: its name, how it is labelled, the units it is shown
in, and how its values combine. A caller reads its fields:

- `name`, a `Symbol`, as a metric of [`chipviewer`](@ref) is named: `:temperature`.
- `label` and `unit`, which label an axis or a colour bar: `"Temperature"`, `"°C"`.
- `engine_unit`, the unit the engine gives its values in, `"K"`. Left out, it is `unit`,
  for a quantity the engine gives in the unit it is shown in.
- `scale` and `offset`, which convert a value in `engine_unit` into `unit`:
  `scale * value + offset`.
- `additive`, whether the values of several *Tiles* add up to the value of the group they
  form. A block's power is the sum of its *Tiles*' powers, so power is additive; a block's
  temperature is not the sum of its *Tiles*' temperatures, so temperature is not. Left out,
  `false`.
- `worse`, which way a value is worse: `:higher`, as for a temperature, where hotter is
  worse; `:lower`, as for a margin to a limit, where less room is worse; or `:none`, where
  neither is, as for a frequency. Left out, `:none`.

# Units

A figure works in one system of units, in and out, which its `units` keyword names:
`:plot`, the default, shows a quantity in `unit`, and `:engine` in `engine_unit`. Every
number a caller gives the figure of a quantity, values, limits, ranges and distances alike,
is in that unit, and so is every number the figure keeps on its plot. A figure reading a
run converts the engine's values with `scale` and `offset` for `:plot`, and takes them as
they are for `:engine`.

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

How a quantity looks, its colour range and colormap, is set for every figure at once by
the package's style, by the quantity's name, whatever unit the quantity is shown in: a
quantity named `:temperature` and shown in °F spans the standard temperatures, 32 to
248 °F. A quantity of a name the style does not know takes its colour range from the
values.

The standard quantities are [`TEMPERATURE`](@ref), [`POWER`](@ref),
[`POWER_DENSITY`](@ref), [`HEAT_FLUX`](@ref), [`TEMPERATURE_DIFFERENCE`](@ref),
[`MARGIN`](@ref) and [`ENERGY`](@ref). Another is made with the constructor, and is given to
a figure wherever a quantity is taken.

# Errors

Throws `ArgumentError` for a `worse` that is not `:higher`, `:lower` or `:none`, and for an
`engine_unit` left out of a quantity that converts, whose `scale` is not 1 or whose
`offset` is not 0.

# Examples
```jldoctest
julia> using CalvanaPlots; using CalvanaPlots: Quantity, TEMPERATURE, POWER

julia> TEMPERATURE.scale * 373.15 + TEMPERATURE.offset  # 373.15 K, shown in °C
100.0

julia> (TEMPERATURE.engine_unit, TEMPERATURE.unit)
("K", "°C")

julia> (TEMPERATURE.additive, TEMPERATURE.worse, POWER.additive)
(false, :higher, true)

julia> slack = Quantity(:slack, "Slack", "ns", 1e9, 0; engine_unit="s", worse=:lower);

julia> values = [3.0 2.0; 1.0 4.0];  # two paths of one group, two times, in ns

julia> groupplot([0.0, 1.0], values; groups=[1, 1], quantity=slack).plot.values[]
1×2 Matrix{Float64}:
 1.0  2.0

julia> Quantity(:slack, "Slack", "ns", 1e9, 0)
ERROR: ArgumentError: Slack converts from the engine's unit, with scale 1.0e9 and offset 0.0; give engine_unit, the unit the engine gives it in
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
    "The unit the engine gives it in, and a figure working in the engine's units shows."
    engine_unit::String
    "The factor from `engine_unit` to `unit`."
    scale::Float64
    "The term added after `scale`, in `unit`."
    offset::Float64
    "Whether a group's values add up, so that a group's value is their sum."
    additive::Bool
    "Which way a value is worse: `:higher`, `:lower`, or `:none`."
    worse::Symbol

    # Validates an invariant no value may be built without: a `worse` outside the three
    # would silently mean no direction. Inner, so that the eight-argument form is checked.
    function Quantity(name, label, unit, engine_unit, scale, offset, additive, worse)
        worse in (:higher, :lower, :none) || throw(
            ArgumentError("worse is $(repr(worse)); expected :higher, :lower or :none")
        )
        return new(name, label, unit, engine_unit, scale, offset, additive, worse)
    end
end

function Quantity(
    name, label, unit, scale, offset; engine_unit=nothing, additive=false, worse=:none
)
    # A quantity that converts names the unit it converts from: left out, a figure in the
    # engine's units would show the converted unit's name beside the engine's values.
    if engine_unit === nothing
        (scale == 1 && offset == 0) || throw(
            ArgumentError(
                "$label converts from the engine's unit, with scale $(Float64(scale)) " *
                "and offset $(Float64(offset)); give engine_unit, the unit the engine " *
                "gives it in",
            ),
        )
        engine_unit = unit
    end
    return Quantity(name, label, unit, engine_unit, scale, offset, additive, worse)
end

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
const TEMPERATURE = Quantity(
    :temperature, "Temperature", "°C", 1.0, -273.15; engine_unit="K", worse=:higher
)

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
const POWER = Quantity(:power, "Power", "W", 1.0, 0.0; additive=true, worse=:higher)

"""
    POWER_DENSITY

The standard [`Quantity`](@ref) of power density, the power made per area: the engine
gives it in W/m², and a figure shows it in W/mm², or in W/m² in the engine's units.

# Examples
```jldoctest
julia> using CalvanaPlots: POWER_DENSITY

julia> POWER_DENSITY.scale * 2.5e5  # 2.5e5 W/m², shown in W/mm²
0.25
```
"""
const POWER_DENSITY = Quantity(
    :power_density, "Power density", "W/mm²", 1e-6, 0.0; engine_unit="W/m²", worse=:higher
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
const HEAT_FLUX = Quantity(
    :heat_flux, "Heat flux", "W/mm²", 1e-6, 0.0; engine_unit="W/m²", worse=:higher
)

"""
    TEMPERATURE_DIFFERENCE

The standard [`Quantity`](@ref) of a difference of temperatures, such as one run's minus
another's: given and shown in kelvin, with no offset, since a difference is the same in K
and in °C. Its colours are kept symmetric about zero.

# Examples
```jldoctest
julia> using CalvanaPlots: TEMPERATURE_DIFFERENCE

julia> TEMPERATURE_DIFFERENCE.scale * -3.5 + TEMPERATURE_DIFFERENCE.offset  # 3.5 K cooler
-3.5
```
"""
const TEMPERATURE_DIFFERENCE = Quantity(
    :temperature_difference, "Temperature difference", "K", 1.0, 0.0; worse=:higher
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
const MARGIN = Quantity(:margin, "Margin", "K", 1.0, 0.0; worse=:lower)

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
const ENERGY = Quantity(:energy, "Energy", "J", 1.0, 0.0; additive=true, worse=:higher)

"""
    _STANDARD_QUANTITIES

The standard quantities, which a metric named like one of them is taken to be.
"""
const _STANDARD_QUANTITIES = (
    TEMPERATURE, POWER, POWER_DENSITY, HEAT_FLUX, TEMPERATURE_DIFFERENCE, MARGIN, ENERGY
)

"""
    _check_quantity(quantity)

Throw `ArgumentError` for a `quantity` that is neither a [`Quantity`](@ref) nor `nothing`,
which names none.
"""
function _check_quantity(quantity)
    (quantity === nothing || quantity isa Quantity) && return nothing
    return throw(
        ArgumentError(
            "quantity is $(repr(quantity)); expected a Quantity, such as " *
            "CalvanaPlots.TEMPERATURE, or nothing",
        ),
    )
end

"""
    _to_shown_unit!(values::AbstractVector{Float64}, quantity) -> values

Convert `values`, given in the engine's unit of `quantity`, into the unit it is shown in, in
place, and return them; `quantity` `nothing` leaves them as they are. Given a quantity as
[`_in_units`](@ref) returns it, the unit is that of the figure's system.
"""
_to_shown_unit!(values::AbstractVector{Float64}, ::Nothing) = values
function _to_shown_unit!(values::AbstractVector{Float64}, quantity::Quantity)
    return values .= quantity.scale .* values .+ quantity.offset
end

"""
    _UNITS

The systems of units a figure works in: `:plot`, each quantity in its `unit`, and
`:engine`, each in its `engine_unit`.
"""
const _UNITS = (:plot, :engine)

"""
    _check_units(units)

Throw `ArgumentError` for `units` that is not one of [`_UNITS`](@ref).
"""
function _check_units(units)
    units in _UNITS && return nothing
    return throw(ArgumentError("units is $(repr(units)); expected :plot or :engine"))
end

"""
    _in_units(quantity, units) -> Union{Quantity,Nothing}

Return `quantity` as a figure working in `units` shows it: as it is for `:plot`; for
`:engine`, shown in its `engine_unit`, with no conversion, so that a value read from the
engine is shown as it is. Plain numbers, `nothing`, stay `nothing`. Throws as
[`_check_units`](@ref) does.
"""
function _in_units(quantity::Quantity, units)
    _check_units(units)
    units === :plot && return quantity
    (; name, label, engine_unit, additive, worse) = quantity
    return Quantity(name, label, engine_unit, engine_unit, 1.0, 0.0, additive, worse)
end
_in_units(::Nothing, units) = (_check_units(units); nothing)

"""
    _difference_unit(quantity) -> String

Return the unit a difference of two values of `quantity` is written in: its unit, but for a
unit offset from its engine's and of the same size, whose difference is in the engine's
unit, K for a temperature in °C; none for plain numbers, `nothing`.
"""
_difference_unit(::Nothing) = ""
function _difference_unit(quantity::Quantity)
    (quantity.offset != 0 && quantity.scale == 1) || return quantity.unit
    return quantity.engine_unit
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

Return the title of an axis showing `quantity`, its label and unit, `Temperature (°C)`;
an empty title for plain numbers, `nothing`.
"""
_axis_label(quantity::Quantity) = "$(quantity.label) ($(quantity.unit))"
_axis_label(::Nothing) = ""
