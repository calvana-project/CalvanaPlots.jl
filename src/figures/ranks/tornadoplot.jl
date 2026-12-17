# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The tornado: how far one answer moves as each setting is moved low and high, drawn as a
# ranking of the settings.

"""
    tornadoplot(settings, low, high; baseline=nothing, quantity=nothing,
                <keyword arguments>)
    tornadoplot(position::GridPosition, settings, low, high; <keyword arguments>)
    tornadoplot!(axis, settings, low, high; <keyword arguments>)

Draw how far one answer, such as a block's peak temperature, moves as each setting is moved:
one row per setting, its answer with the setting `low` and with it `high` as two dots in the
style's colours for low and high, joined, the widest gap on top. `baseline`, the answer with
no setting moved, is one dotted line across the rows. `tornadoplot` returns the figure, the
axis and the plot, with a legend to the right, shown as `rankplot`'s is; given a
`position`, such as `figure[1, 2]`, it draws there and returns the axis and the plot;
`tornadoplot!` draws into an existing axis and returns the plot, adding to the key of an
axis a figure made, and drawing none beside an axis of the caller's.

The answers and `baseline` are in the figure's `units` of `quantity`, as [`rankplot`](@ref)
takes them: `:plot`, the default, a temperature in °C, or `:engine`, in K; or plain numbers
where `quantity` is `nothing`. A row with an answer that is not finite has one dot or none,
and goes last.

The figure is a [`rankplot`](@ref) of the settings, its dots `:low` and `:high`, ranked by
their gap, with `baseline` as its reference, named `"baseline"`; it takes `rankplot`'s other
keywords, such as `color`, the colour of the lines and the baseline, grey where none is
given. A `baseline` that is not finite is not drawn. A second call
into the same axis draws another tornado's answers on the rows of the same settings, as a
run compared against, and its `baseline` is not drawn.

# Errors

- `DimensionMismatch` for `low` or `high` with not one answer per setting.
- `ArgumentError` for a `quantity` that is not a [`Quantity`](@ref), and for `dots`, `sort`,
  `reference` or `reference_label`, which the tornado sets itself.

# Examples
```jldoctest
julia> using CalvanaPlots

julia> settings = ["sink transfer", "paste thickness", "ambient"];

julia> low, high = [95.0, 84.0, 85.0], [79.0, 89.0, 87.0];  # the GPU's peak, in °C

julia> figure, axis, plot = tornadoplot(
           settings, low, high; baseline=86.0, quantity=CalvanaPlots.TEMPERATURE
       );

julia> plot.names[]  # top first: the sink moves the peak by 16 K, the ambient by 2
3-element Vector{String}:
 "sink transfer"
 "paste thickness"
 "ambient"
```
"""
function tornadoplot(
    settings::AbstractVector,
    low::AbstractVector{<:Real},
    high::AbstractVector{<:Real};
    figure=(;),
    kwargs...,
)
    return _figure_form(_rank_in!, figure, tornadoplot!, settings, low, high; kwargs...)
end

function tornadoplot(position::Makie.GridPosition, args...; kwargs...)
    return _position_form(_rank_in!, position, tornadoplot!, args...; kwargs...)
end

"""
    tornadoplot!(axis, settings, low, high; <keyword arguments>)

Draw a [`tornadoplot`](@ref) into `axis` and return the plot; into an axis that holds a
ranking, as a run compared against, on its rows.
"""
function tornadoplot!(
    axis::Makie.Axis,
    settings::AbstractVector,
    low::AbstractVector{<:Real},
    high::AbstractVector{<:Real};
    baseline=nothing,
    color=_STYLE.tornadoplot.color,
    kwargs...,
)
    set_by_the_tornado = (
        dots="its dots are :low and :high",
        sort="it ranks its rows by the gap between low and high",
        reference="give the answer with no setting moved as baseline",
        reference_label="its reference is the baseline, named so",
    )
    for (name, reason) in pairs(set_by_the_tornado)
        haskey(kwargs, name) && throw(
            ArgumentError("tornadoplot takes no $name=$(repr(kwargs[name])): $reason")
        )
    end
    length(low) == length(high) == length(settings) || throw(
        DimensionMismatch(
            "$(length(low)) answers low and $(length(high)) high for " *
            "$(length(settings)) settings; expected one of each per setting",
        ),
    )
    order = _gap_order(low, high)
    # A run compared against takes the first ranking's order, so it is given none.
    first_call = !any(plot -> plot isa RankPlot, axis.scene.plots)
    return rankplot!(
        axis,
        settings[order],
        [low high][order, :];
        dots=[:low, :high],
        sort=first_call ? :given : nothing,
        reference=baseline,
        reference_label="baseline",
        color,
        kwargs...,
    )
end
