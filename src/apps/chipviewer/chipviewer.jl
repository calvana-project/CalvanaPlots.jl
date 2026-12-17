# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The viewer: a stackplot3d with its controls, all of them Makie's own widgets, so that it
# runs on any backend; GLMakie's window is the one it is laid out for.

"""
    chipviewer(chip::CompiledChip, catalog::CompiledCatalog; metrics=(;), units=:plot)
        -> @NamedTuple{figure, scene, plot, controls}

Open a chip in an interactive 3D view: its *Layers* as boxes to rotate, zoom and explode,
each *Tile* coloured by a metric chosen from `metrics`, with groups, selection and hover.
`chip` and `catalog` are what `compile_chip` returns. Display `figure` with a Makie backend,
GLMakie for a window.

`metrics` is a NamedTuple of vectors, each with one value per *Tile* or one per state, as
[`stackplot3d`](@ref) takes them, listed in the metric menu in its order: for example
`(temperature=T, power=P)`. A metric named like a standard [`Quantity`](@ref) is taken to be
it: `temperature` is [`TEMPERATURE`](@ref), spanning 0 to 120 °C unless "relative" is on.
`units` is the system of units the viewer works in, as `Quantity` says: with `:plot`, the
default, a temperature is given and shown in °C; with `:engine`, in K, as the engine gives
it. The colour bar names the metric and its unit. A *Tile* with no value, `NaN`, is drawn
grey: give `NaN`, not `0`, for a *Tile* the quantity does not apply to, such as the power
of a heatsink.

Throws `ArgumentError` for a metric named `none`, the menu's entry for no metric, and for
`units` neither `:plot` nor `:engine`; `DimensionMismatch` for a metric with neither one
value per *Tile* nor one per state.

The figure holds:

- on the left, a toggle for each *Layer*, the highest first, as the stack reads; a *Layer*
  held at a fixed temperature, such as the ambient air, starts hidden;
- the scene, with a navigation gizmo in its corner, whose axes a click turns the view along,
  and a grid under the stack;
- the colour bar of the metric shown;
- on the right, the metric menu and "relative"; sliders for explode, thickness, inset and
  radial explode; "inverse view", which turns the stack upside down, and "coupling lines",
  which join each pair of vertically coupled *Tiles*; the grouping menu, by path level or by
  domain, and the groups' names.

A click on a *Tile* selects its group where groups are shown, and the radial explode then
moves the groups away from it, or the *Tile* alone; a click beside the chip clears the
selection. A drag rotates the view, and hovering a *Tile* names it.

`controls` holds the widgets by name, for a script to read or set them: `metric`,
`relative`, `explode`, `thickness`, `inset`, `radial`, `inverted`, `couplings`, `grouping`,
`names` and `layers`, one toggle per *Layer* in the stack's order.

# Examples
```julia
using CalvanaEngine, CalvanaPlots, GLMakie

(; chip, catalog) = compile_chip(load_config("chip.yaml"), load_floorplan("floorplan.yaml"))
(; figure) = chipviewer(chip, catalog; metrics=(temperature=T, power=P), units=:engine)
display(figure)
```
"""
function chipviewer(
    chip::CompiledChip, catalog::CompiledCatalog; metrics::NamedTuple=(;), units=:plot
)
    stack = stack_geometry(chip, catalog)
    _check_metrics(metrics, _tile_counts(stack))
    _check_units(units)
    figure = Makie.Figure(; size=(1500, 900))
    scene = Makie.LScene(figure[1, 2]; show_axis=false)
    # A metric menu entry of "none" is a vector of NaN, drawn in `nan_color`: the plot keeps
    # one kind of colour, a vector, whatever the menu shows.
    nothing_shown = fill(NaN, ntiles(chip))
    first_metric = isempty(metrics) ? nothing : first(keys(metrics))
    plot = stackplot3d!(
        scene,
        stack;
        color=first_metric === nothing ? nothing_shown : metrics[first_metric],
        quantity=_standard_quantity(first_metric),
        units,
        show_fixed=true,
        hidden=[geometry.name for geometry in stack if geometry.fixed],
        couplings=[(row.a, row.b) for row in edges(vertical(chip))],
    )
    Makie.Colorbar(
        figure[1, 3],
        plot;
        label=_colorbar_label(first_metric, units),
        tellheight=false,
        height=Makie.Relative(0.6),
    )
    layers = _layer_toggles!(figure[1, 1], plot, stack)
    panel = figure[1, 4] = Makie.GridLayout(; valign=:top, tellheight=false)
    metric, relative = _colour_controls!(panel, plot, figure, metrics, nothing_shown, units)
    explode, thickness, inset, radial, inverted, couplings = _view_controls!(
        panel, plot, stack
    )
    grouping, names = _group_controls!(panel, plot, chip, catalog, stack)
    Makie.Label(
        panel[6, 1:2],
        "drag: rotate · scroll: zoom · right drag: pan · click: select";
        fontsize=_STYLE.label_fontsize,
        color=_STYLE.hint_color,
    )
    Makie.colsize!(figure.layout, 2, Makie.Relative(0.62))
    _add_floor!(scene, plot, stack)
    gizmo = _add_gizmo!(figure[1, 2], scene)
    _handle_clicks!(figure, scene, plot, stack, gizmo)
    Makie.DataInspector(figure)
    controls = (;
        metric,
        relative,
        explode,
        thickness,
        inset,
        radial,
        inverted,
        couplings,
        grouping,
        names,
        layers,
    )
    return (; figure, scene, plot, controls)
end

"""
    _check_metrics(metrics::NamedTuple, counts)

Throw for a metric the viewer cannot show: `ArgumentError` for one named `none`, the menu's
own entry for no metric, or not of numbers, and `DimensionMismatch` for one with neither one
value per *Tile* nor one per state. `counts` is what [`_tile_counts`](@ref) returns.
"""
function _check_metrics(metrics::NamedTuple, counts)
    haskey(metrics, :none) && throw(
        ArgumentError(
            "a metric is named `none`, which the menu uses for no metric; " *
            "expected another name",
        ),
    )
    for values in metrics
        _check_color(values)
        values isa AbstractVector || throw(
            ArgumentError("a metric is $(typeof(values)); expected a vector of numbers")
        )
        _tile_values(values, counts)
    end
    return nothing
end

"""
    _colorbar_label(name, units) -> String

Return the colour bar's label for the metric `name`: a standard quantity's label and its
unit in `units`, the name itself for another metric, and nothing for none.
"""
function _colorbar_label(name, units)
    name === nothing && return ""
    quantity = _standard_quantity(name)
    return quantity === nothing ? string(name) : _axis_label(_in_units(quantity, units))
end

"""
    _layer_toggles!(cell, plot, stack) -> Vector{Toggle}

Lay out one toggle per *Layer* in `cell`, the highest first, each hiding its *Layer* when
off, and return them in the order of `stack`.
"""
function _layer_toggles!(cell, plot, stack)
    layout = cell[] = Makie.GridLayout(; valign=:center, tellheight=false)
    Makie.Label(layout[1, 1:2], "Layers"; font=_STYLE.title_font, halign=:left)
    toggles = Vector{Any}(undef, length(stack))
    for (row, code) in enumerate(reverse(eachindex(stack)))
        geometry = stack[code]
        toggles[code] = Makie.Toggle(layout[row + 1, 1]; active=(!geometry.fixed))
        Makie.Label(layout[row + 1, 2], string(geometry.name); halign=:left)
    end
    for toggle in toggles
        Makie.on(toggle.active) do _
            return plot.hidden = [
                stack[code].name for code in eachindex(stack) if !toggles[code].active[]
            ]
        end
    end
    return toggles
end

"""
    _colour_controls!(panel, plot, figure, metrics, nothing_shown, units) -> Tuple

Lay out the metric menu and the *relative* toggle in `panel`, and return them; a metric
chosen is labelled in `units`.
"""
function _colour_controls!(panel, plot, figure, metrics, nothing_shown, units)
    section = panel[1, 1:2] = Makie.GridLayout()
    Makie.Label(section[1, 1:2], "Colour"; font=_STYLE.title_font, halign=:left)
    options = ["none"; [string(name) for name in keys(metrics)]]
    metric = Makie.Menu(section[2, 1:2]; options, default=options[min(2, end)], width=220)
    relative = Makie.Toggle(section[3, 1])
    Makie.Label(section[3, 2], "relative"; halign=:left)
    colorbar = only(filter(block -> block isa Makie.Colorbar, figure.content))
    Makie.on(metric.selection) do choice
        name = choice == "none" ? nothing : Symbol(choice)
        plot.color = name === nothing ? nothing_shown : metrics[name]
        plot.quantity = _standard_quantity(name)
        return colorbar.label = _colorbar_label(name, units)
    end
    Makie.on(active -> plot.relative = active, relative.active)
    return metric, relative
end

"""
    _view_controls!(panel, plot, stack) -> Tuple

Lay out the sliders for explode, thickness, inset and radial explode, and the *inverse view*
and *coupling lines* toggles, in `panel`, and return them.
"""
function _view_controls!(panel, plot, stack)
    Makie.Label(panel[2, 1:2], "View"; font=_STYLE.title_font, halign=:left, valign=:bottom)
    # Explode reaches twice the stack's height, so that every Layer can stand well apart.
    height = sum(geometry -> geometry.thickness, stack; init=0.0)
    explode_range = range(0, 2 * max(height, eps()); length=201)
    sliders = Makie.SliderGrid(
        panel[3, 1:2],
        (label="explode", range=explode_range, startvalue=0),
        (label="thickness", range=0:0.01:1, startvalue=0),
        (label="inset", range=0:0.01:1, startvalue=0),
        (label="radial", range=0:0.01:1.5, startvalue=0);
        width=320,
    )
    explode, thickness, inset, radial = sliders.sliders
    toggles = panel[4, 1:2] = Makie.GridLayout()
    inverted = Makie.Toggle(toggles[1, 1])
    Makie.Label(toggles[1, 2], "inverse view"; halign=:left)
    couplings = Makie.Toggle(toggles[1, 3]; active=true)
    Makie.Label(toggles[1, 4], "coupling lines"; halign=:left)
    Makie.on(active -> plot.inverted = active, inverted.active)
    Makie.on(active -> plot.show_couplings = active, couplings.active)
    Makie.on(value -> plot.explode = value, explode.value)
    Makie.on(value -> plot.thickness_blend = value, thickness.value)
    Makie.on(value -> plot.inset = _inset_fraction(value), inset.value)
    Makie.on(value -> plot.radial = value, radial.value)
    return explode, thickness, inset, radial, inverted, couplings
end

"""
    _group_controls!(panel, plot, chip, catalog, stack) -> Tuple

Lay out the grouping menu and the names toggle in `panel`, and return them. Choosing a
grouping clears the selection.
"""
function _group_controls!(panel, plot, chip, catalog, stack)
    section = panel[5, 1:2] = Makie.GridLayout()
    Makie.Label(section[1, 1:2], "Groups"; font=_STYLE.title_font, halign=:left)
    levels = ["path level $level" for level in 1:_deepest_level(stack)]
    domains = ["voltage domain", "clock domain", "power model"]
    grouping = Makie.Menu(section[2, 1:2]; options=["none"; levels; domains], width=220)
    names = Makie.Toggle(section[3, 1]; active=true)
    Makie.Label(section[3, 2], "names"; halign=:left)
    Makie.on(grouping.selection) do choice
        (; groups, labels) = _grouping(choice, chip, catalog, stack)
        plot.selection = Int[]
        plot.radial_centre = nothing
        plot.groups = groups
        return plot.group_names = labels
    end
    Makie.on(active -> plot.show_names = active, names.active)
    return grouping, names
end

"""
    _grouping(choice::AbstractString, chip, catalog, stack)
        -> @NamedTuple{groups, labels}

Return the groups the grouping menu's `choice` names, one number per *Tile*, and their
labels, or `nothing` for both where it names none.
"""
function _grouping(choice::AbstractString, chip, catalog, stack)
    choice == "none" && return (; groups=nothing, labels=nothing)
    if startswith(choice, "path level ")
        (; groups, names) = _level_groups(stack, parse(Int, last(split(choice))))
        return (; groups, labels=names)
    end
    kind = Dict(
        "voltage domain" => VoltageDomain,
        "clock domain" => ClockDomain,
        "power model" => PowerModelType,
    )[choice]
    groups = Int.(codes(chip, kind))
    labels = [describe(catalog, kind, code) for code in 1:maximum(groups; init=0)]
    return (; groups, labels)
end

"""
    _add_floor!(scene, plot, stack)

Draw a light grid under the lowest *Layer* drawn, following the explode and the thickness.
"""
function _add_floor!(scene, plot, stack)
    map!(
        plot.attributes, [:drawn_levels, :show_fixed, :hidden], :floor_points
    ) do levels, show, hidden
        drawn = [
            levels[code].bottom for
            code in eachindex(stack) if _is_drawn(stack[code], show, hidden)
        ]
        isempty(drawn) && return Makie.Point3f[]
        # The grid sits below the lowest bottom face by a hundredth of the stack's height,
        # so that it never shows through that face.
        height = maximum(level -> level.bottom + level.thickness, levels) - minimum(drawn)
        z = minimum(drawn) - height / 100
        return [Makie.Point3f(point...) for line in _floor_grid(stack, z) for point in line]
    end
    Makie.linesegments!(
        scene,
        plot.floor_points;
        color=_STYLE.chipviewer.floor_color,
        linewidth=_STYLE.chipviewer.floor_width,
        inspectable=false,
    )
    return nothing
end

"""
    _GIZMO_AXES

The directions of the navigation gizmo's balls, the three axes and then their opposites,
with the colour and size of each.
"""
const _GIZMO_AXES = (
    directions=Makie.Vec3f[
        (1, 0, 0), (0, 1, 0), (0, 0, 1), (-1, 0, 0), (0, -1, 0), (0, 0, -1)
    ],
    colors=[:red, :green, :blue, (:red, 0.35), (:green, 0.35), (:blue, 0.35)],
    sizes=[16, 16, 16, 11, 11, 11],
)

"""
    _add_gizmo!(cell, main::LScene) -> Scatter

Draw a navigation gizmo in the lower left corner of `cell`: the three axes as coloured
balls, turning with `main`'s camera. Return the balls, which a click turns the view along.
"""
function _add_gizmo!(cell, main)
    gizmo = Makie.LScene(
        cell;
        width=110,
        height=110,
        halign=:left,
        valign=:bottom,
        tellwidth=false,
        tellheight=false,
        show_axis=false,
    )
    # The gizmo follows the main camera and never moves on its own: its own camera's mouse
    # and keyboard speeds are zero.
    settings = Makie.cameracontrols(gizmo.scene).settings
    for speed in (:mouse_rotationspeed, :mouse_translationspeed, :mouse_zoomspeed)
        settings[speed][] = 0
    end
    for speed in (:keyboard_rotationspeed, :keyboard_translationspeed, :keyboard_zoomspeed)
        settings[speed][] = 0
    end
    (; directions, colors, sizes) = _GIZMO_AXES
    axes = [Makie.Point3f(0) => Makie.Point3f(direction) for direction in directions[1:3]]
    Makie.linesegments!(
        gizmo, axes; color=repeat(colors[1:3]; inner=2), linewidth=2, inspectable=false
    )
    balls = Makie.scatter!(
        gizmo, Makie.Point3f.(directions); color=colors, markersize=sizes, inspectable=false
    )
    Makie.text!(
        gizmo,
        Makie.Point3f.(1.35 .* directions[1:3]);
        text=["x", "y", "z"],
        align=(:center, :center),
        fontsize=_STYLE.label_fontsize,
        inspectable=false,
    )
    camera = Makie.cameracontrols(main.scene)
    Makie.onany(camera.eyeposition, camera.lookat, camera.upvector) do eye, lookat, up
        direction = Makie.normalize(eye - lookat)
        return Makie.update_cam!(gizmo.scene, 4 * direction, Makie.Vec3f(0), up)
    end
    Makie.notify(camera.eyeposition)
    return balls
end

"""
    _handle_clicks!(figure, scene, plot, stack, gizmo)

Select on a click in `scene`, and turn the view on a click on `gizmo`'s balls. A press and a
release with no drag between them is a click; a drag is left to the camera.
"""
function _handle_clicks!(figure, scene, plot, stack, gizmo)
    # Each mesh of the plot, and the Layer it draws; a Layer with no Tiles has none.
    drawn = [geometry for geometry in stack if !isempty(geometry.rects)]
    layer_of = Dict(zip(filter(child -> child isa Makie.Mesh, plot.plots), drawn))
    pressed = Ref(Makie.Point2f(NaN))
    # Ahead of the camera, which takes a left press in the scene, and the release that ends
    # it, to rotate the view: this handler takes no event, so the camera still gets them.
    Makie.on(Makie.events(figure).mousebutton; priority=1) do event
        event.button == Makie.Mouse.left || return Makie.Consume(false)
        # Makie gives the position as a tuple, which does not subtract from a point.
        position = Makie.Point2f(Makie.events(figure).mouseposition[])
        if event.action == Makie.Mouse.press
            pressed[] = position
            return Makie.Consume(false)
        end
        # A drag of a few pixels is still a click: a hand is never perfectly still.
        Makie.norm(position - pressed[]) <= 3 || return Makie.Consume(false)
        # The lines drawn over the Tiles take the clicks that land on them, so the click
        # goes to the nearest Tile, or gizmo ball, within a few pixels of the pointer.
        hits = Makie.pick_sorted(figure.scene, position, 6)
        wanted((picked, _)) = picked === gizmo || haskey(layer_of, picked)
        target = findfirst(wanted, hits)
        if target !== nothing && first(hits[target]) === gizmo
            _turn_view!(scene, _GIZMO_AXES.directions[last(hits[target])])
        elseif target !== nothing
            picked, index = hits[target]
            tile = layer_of[picked].tiles[_box_of(index)]
            _apply_selection!(plot, _select(Makie.to_value(plot.groups), tile))
        elseif Makie.is_mouseinside(scene.scene)
            _apply_selection!(plot, _select(Makie.to_value(plot.groups), nothing))
        end
        return Makie.Consume(false)
    end
    return nothing
end

"""
    _apply_selection!(plot, chosen)

Set `plot`'s selection and its radial explode's centre to what [`_select`](@ref) returned.
"""
function _apply_selection!(plot, chosen)
    plot.selection = chosen.selection
    plot.radial_centre = chosen.centre
    return nothing
end

"""
    _turn_view!(scene::LScene, direction)

Turn `scene`'s camera to look along `direction` at what it looks at, from the same distance.
"""
function _turn_view!(scene, direction)
    camera = Makie.cameracontrols(scene.scene)
    lookat = camera.lookat[]
    distance = Makie.norm(camera.eyeposition[] - lookat)
    # Looking straight down or up, the y axis is up on the screen; otherwise z is.
    up = abs(direction[3]) == 1 ? Makie.Vec3f(0, 1, 0) : Makie.Vec3f(0, 0, 1)
    Makie.update_cam!(scene.scene, lookat + distance * direction, lookat, up)
    return nothing
end
