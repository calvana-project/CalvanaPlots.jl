# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The frame every figure is drawn in, shared by the figures of every subject: the figure
# form and the position form, what a figure may write on an axis it is given, the one time
# unit of an axis whichever figures draw time into it, and the system of units a plot
# joining an axis takes from it.

"""
    _figure_form(draw_in!, figure, args...; kwargs...) -> Makie.FigureAxisPlot

Make a figure with the attributes `figure` and draw in its first cell with
`draw_in!(position, args...; kwargs...)`, which returns the axis it made and the plot.
"""
function _figure_form(draw_in!, figure, args...; kwargs...)
    fig = Makie.Figure(; figure...)
    return Makie.FigureAxisPlot(fig, draw_in!(fig[1, 1], args...; kwargs...)...)
end

"""
    _position_form(draw_in!, position, args...; kwargs...) -> Makie.AxisPlot

Draw at `position`, a cell of a figure, with `draw_in!(position, args...; kwargs...)`,
which returns the axis it made and the plot.
"""
function _position_form(draw_in!, position, args...; kwargs...)
    return Makie.AxisPlot(draw_in!(position, args...; kwargs...)...)
end

"""
    _TICKS

The ticks a figure wrote on each axis, by the name of the ticks, `:xticks` or `:yticks`, so
that a later plot tells them from ticks the caller set.
"""
const _TICKS = WeakKeyDict{Makie.Axis,Dict{Symbol,Any}}()

"""
    _name_ticks!(axis, name::Symbol, ticks)

Set the ticks `name` of `axis`, `:xticks` or `:yticks`, to `ticks`, positions and the names
written there, where they are still Makie's automatic ticks or the ones a figure wrote last;
ticks the caller set, before or since, are left as they are.
"""
function _name_ticks!(axis, name::Symbol, ticks)
    current = getproperty(axis, name)[]
    written = get(get(_TICKS, axis, Dict{Symbol,Any}()), name, nothing)
    (current isa Makie.Automatic || (written !== nothing && current === written)) ||
        return nothing
    setproperty!(axis, name, ticks)
    get!(Dict{Symbol,Any}, _TICKS, axis)[name] = getproperty(axis, name)[]
    return nothing
end

"""
    _label_if_empty!(axis, name::Symbol, label)

Set the title `name` of `axis`, `:xlabel` or `:ylabel`, to `label`, where the axis has no
title there and `label` is not empty.
"""
function _label_if_empty!(axis, name::Symbol, label)
    isempty(getproperty(axis, name)[]) && !isempty(label) && setproperty!(axis, name, label)
    return nothing
end

"""
    _shown_quantity(plot) -> Union{Quantity,Nothing}

Return the quantity `plot`'s values are, in the units it works in, as [`_in_units`](@ref)
gives it from its `quantity` and `units`.
"""
function _shown_quantity(plot)
    return _in_units(Makie.to_value(plot.quantity), Makie.to_value(plot.units))
end

"""
    _axis_units(axis) -> Union{Symbol,Nothing}

Return the system of units the plots drawn in `axis` work in: the `units` of the first plot
drawn there that has them, and `nothing` where none has.
"""
function _axis_units(axis)
    for plot in axis.scene.plots
        haskey(plot, :units) && return Makie.to_value(plot.units)
    end
    return nothing
end

"""
    _joined_units(axis, units) -> Symbol

Return the system of units a plot drawn into `axis` works in: `units` where it is given;
left out, `nothing`, that of the plots drawn there already, as [`_axis_units`](@ref) gives
it, and `:plot` in an axis that holds none.
"""
_joined_units(axis, units) = something(units, _axis_units(axis), :plot)

"""
    _drawn_time_unit(plot) -> Union{String,Nothing}

Return the name of the unit `plot` draws time in, and `nothing` where it draws no time. A
figure drawing time adds a method; any other plot answers for the plots it holds.
"""
function _drawn_time_unit(plot::Makie.Plot)
    for child in plot.plots
        unit = _drawn_time_unit(child)
        unit === nothing || return unit
    end
    return nothing
end

"""
    _axis_time_unit(axis) -> Union{String,Nothing}

Return the name of the unit time is drawn in, in `axis` and the axes sharing its cell, by
the first plot drawing time there, and `nothing` where none does.
"""
function _axis_time_unit(axis)
    for ax in _axes_in_cell(axis), plot in ax.scene.plots
        unit = _drawn_time_unit(plot)
        unit === nothing || return unit
    end
    return nothing
end

"""
    _joined_time_unit(axis, time_unit, times) -> @NamedTuple{unit::String, factor::Float64}

Return the unit a figure drawing `times`, in s, into `axis` draws them in: the unit time is
drawn in there already, whichever figure drew it, warning where `time_unit` names another;
otherwise the one named `time_unit`, or the one that reads best for `times`.
"""
function _joined_time_unit(axis, time_unit, times)
    unit = _axis_time_unit(axis)
    unit === nothing && return _shown_time_unit(time_unit, times)
    time_unit === nothing ||
        _shown_time_unit(time_unit, times).unit == unit ||
        @warn "the axis's time is in $unit; drawing in $unit, not $(repr(time_unit))"
    return _named_time_unit(unit)
end
