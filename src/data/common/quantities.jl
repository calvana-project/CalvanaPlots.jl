# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The quantities a figure's values can be, free of any plotting library: how each is named
# and labelled, the unit it is shown in, and the colour range it spans.

"""
    Quantity(name, label, unit, scale, offset, range)

A quantity a figure's values can be: its name, how it is labelled, the unit it is shown in,
and the colour range it spans. A caller reads its fields:

- `name`, a `Symbol`, as a metric of [`chipviewer`](@ref) is named: `:temperature`.
- `label` and `unit`, which label an axis or a colour bar: `"Temperature"`, `"°C"`.
- `scale` and `offset`, which convert a value given in the engine's unit into the unit
  shown: shown = `scale * value + offset`.
- `range`, the colour range in the unit shown, fixed whatever the values, so that two
  figures of one quantity compare; `nothing` leaves the range to the values.

[`TEMPERATURE`](@ref) is the standard one. Another is made with the constructor, and is
given to a figure wherever a quantity is taken.

# Examples
```jldoctest
julia> using CalvanaPlots: Quantity, TEMPERATURE

julia> TEMPERATURE.scale * 373.15 + TEMPERATURE.offset  # 373.15 K, shown in °C
100.0

julia> power_density = Quantity(:power_density, "Power density", "W/mm²", 1e-6, 0, nothing);

julia> power_density.scale * 2.5e5  # 2.5e5 W/m², shown in W/mm²
0.25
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
    "The colour range in the unit shown, or `nothing` to leave it to the values."
    range::Union{Nothing,NTuple{2,Float64}}
end

"""
    TEMPERATURE

The standard [`Quantity`](@ref) of temperature: given in kelvin, as the engine gives it,
shown in °C, and spanning 0 to 120 °C.

# Examples
```jldoctest
julia> using CalvanaPlots: TEMPERATURE

julia> (TEMPERATURE.unit, TEMPERATURE.range)
("°C", (0.0, 120.0))
```
"""
const TEMPERATURE = Quantity(:temperature, "Temperature", "°C", 1.0, -273.15, (0.0, 120.0))

"""
    _STANDARD_QUANTITIES

The standard quantities, which a metric named like one of them is taken to be.
"""
const _STANDARD_QUANTITIES = (TEMPERATURE,)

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
