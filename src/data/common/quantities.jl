# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The quantities a figure's values can be, free of any plotting library: how each is named
# and labelled, and the unit it is shown in. How each looks is the style's.

"""
    Quantity(name, label, unit, scale, offset; additive=false, worse=:none)

A quantity a figure's values can be: its name, how it is labelled, the unit it is shown in,
and how its values combine. A caller reads its fields:

- `name`, a `Symbol`, as a metric of [`chipviewer`](@ref) is named: `:temperature`.
- `label` and `unit`, which label an axis or a colour bar: `"Temperature"`, `"°C"`.
- `scale` and `offset`, which convert a value given in the engine's unit into the unit
  shown: shown = `scale * value + offset`.
- `additive`, whether the values of several *Tiles* add up to the value of the group they
  form. A block's power is the sum of its *Tiles*' powers, so power is additive; a block's
  temperature is not the sum of its *Tiles*' temperatures, so temperature is not. Left out,
  `false`.
- `worse`, which way a value is worse: `:higher`, as for a temperature, where hotter is
  worse; `:lower`, as for a margin to a limit, where less room is worse; or `:none`, where
  neither is, as for a frequency. Left out, `:none`.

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

Throws `ArgumentError` for a `worse` that is not `:higher`, `:lower` or `:none`.

# Examples
```jldoctest
julia> using CalvanaPlots; using CalvanaPlots: Quantity, TEMPERATURE, POWER

julia> TEMPERATURE.scale * 373.15 + TEMPERATURE.offset  # 373.15 K, shown in °C
100.0

julia> (TEMPERATURE.additive, TEMPERATURE.worse, POWER.additive)
(false, :higher, true)

julia> slack = Quantity(:slack, "Slack", "ns", 1e9, 0; worse=:lower);  # less is worse

julia> values = [3e-9 2e-9; 1e-9 4e-9];  # two paths of one group, two times, in s

julia> groupplot([0.0, 1.0], values; groups=[1, 1], quantity=slack).plot.values[]
1×2 Matrix{Float64}:
 1.0e-9  2.0e-9

julia> Quantity(:slack, "Slack", "ns", 1e9, 0; worse=:less)
ERROR: ArgumentError: worse is :less; expected :higher, :lower or :none
[...]
```
"""
struct Quantity
    "The quantity's name, as a metric is named."
    name::Symbol
    "The label of an axis or a colour bar showing it."
    label::String
    "The unit it is shown in."
    unit::String
    "The factor from the engine's unit to the unit shown."
    scale::Float64
    "The term added after `scale`, in the unit shown."
    offset::Float64
    "Whether a group's values add up, so that a group's value is their sum."
    additive::Bool
    "Which way a value is worse: `:higher`, `:lower`, or `:none`."
    worse::Symbol

    # Validates an invariant no value may be built without: a `worse` outside the three
    # would silently mean no direction. Inner, so that the seven-argument form is checked.
    function Quantity(name, label, unit, scale, offset, additive, worse)
        worse in (:higher, :lower, :none) || throw(
            ArgumentError("worse is $(repr(worse)); expected :higher, :lower or :none")
        )
        return new(name, label, unit, scale, offset, additive, worse)
    end
end

function Quantity(name, label, unit, scale, offset; additive=false, worse=:none)
    return Quantity(name, label, unit, scale, offset, additive, worse)
end

"""
    TEMPERATURE

The standard [`Quantity`](@ref) of temperature: given in kelvin, as the engine gives it,
and shown in °C. Its colours span a fixed range, 0 to 120 °C, whatever the values, so that
two figures of it compare.

# Examples
```jldoctest
julia> using CalvanaPlots: TEMPERATURE

julia> (TEMPERATURE.label, TEMPERATURE.unit)
("Temperature", "°C")
```
"""
const TEMPERATURE = Quantity(:temperature, "Temperature", "°C", 1.0, -273.15; worse=:higher)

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

The standard [`Quantity`](@ref) of power density, the power made per area: given in W/m²,
as the engine gives it, and shown in W/mm².

# Examples
```jldoctest
julia> using CalvanaPlots: POWER_DENSITY

julia> POWER_DENSITY.scale * 2.5e5  # 2.5e5 W/m², shown in W/mm²
0.25
```
"""
const POWER_DENSITY = Quantity(
    :power_density, "Power density", "W/mm²", 1e-6, 0.0; worse=:higher
)

"""
    HEAT_FLUX

The standard [`Quantity`](@ref) of heat flux, the heat crossing a face per area: given in
W/m² and shown in W/mm², as [`POWER_DENSITY`](@ref) is, and coloured apart from it.

# Examples
```jldoctest
julia> using CalvanaPlots: HEAT_FLUX, POWER_DENSITY

julia> (HEAT_FLUX.unit, HEAT_FLUX.unit == POWER_DENSITY.unit)
("W/mm²", true)
```
"""
const HEAT_FLUX = Quantity(:heat_flux, "Heat flux", "W/mm²", 1e-6, 0.0; worse=:higher)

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
place, and return them; `quantity` `nothing` leaves them as they are.
"""
_to_shown_unit!(values::AbstractVector{Float64}, ::Nothing) = values
function _to_shown_unit!(values::AbstractVector{Float64}, quantity::Quantity)
    return values .= quantity.scale .* values .+ quantity.offset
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
    _default_reduction(quantity) -> Function

Return how a group's values of `quantity` become one where no `reduction` is given: their
sum where they add up, their worst where a way is worse, and their mean otherwise and for
plain numbers, `nothing`.
"""
function _default_reduction(quantity::Quantity)
    quantity.additive && return sum
    quantity.worse === :higher && return maximum
    quantity.worse === :lower && return minimum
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
