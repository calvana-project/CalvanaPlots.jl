# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# A chip's geometry as a figure draws it, free of any plotting library: each *Layer* as the
# rectangles of its *Tiles*, placed between its bottom face and its top face.

"""
    LayerGeometry

One *Layer* of a chip, as the boxes a 3D view draws: the rectangles of every *Tile* on it,
each extruded from the *Layer*'s bottom face to its top face. [`stack_geometry`](@ref)
returns one for each *Layer*.

A caller reads its fields: `name`, `bottom`, `thickness`, `fixed`, `rects`, `tiles` and
`leaves`. A *Tile* whose *Region* is several rectangles appears once in `tiles`, and its
*Leaf* once in `leaves`, for each of them.
"""
struct LayerGeometry
    "The *Layer*'s name."
    name::Symbol
    "The *Elevation* of the *Layer*'s bottom face, in the documents' unit of length."
    bottom::Float64
    "The *Layer*'s thickness, in the documents' unit of length."
    thickness::Float64
    "Whether the *Layer* is held at a fixed temperature, as the ambient air is."
    fixed::Bool
    "Every rectangle of every *Tile* on the *Layer*, *Tile* by *Tile* in number order."
    rects::Vector{AARect}
    "The number of the *Tile* each rectangle belongs to, by position in `rects`."
    tiles::Vector{Int}
    "The path of the *Leaf* each rectangle's *Tile* belongs to, `nothing` for none."
    leaves::Vector{Union{String,Nothing}}
end

"""
    stack_geometry(regions, codes, layers; leaves=nothing) -> Vector{LayerGeometry}

Group a chip's *Tiles* by *Layer*, as the boxes a 3D view draws, one
[`LayerGeometry`](@ref) for each entry of `layers`, in the same order.

# Arguments
- `regions::AbstractVector{AARegion}`: each *Tile*'s *Region*, by *Tile* number.
- `codes::AbstractVector{<:Integer}`: each *Tile*'s *Layer*, as a position in `layers`.
- `layers::AbstractVector{<:NamedTuple}`: each *Layer*'s `name` (a `Symbol`), `bottom` (the
  *Elevation* of its bottom face), `thickness`, and `fixed` (whether it is held at a fixed
  temperature).
- `leaves`: each *Tile*'s *Leaf* path, by *Tile* number, `nothing` for a *Tile* with none.
  Left out, no *Tile* has one.

A *Layer* with no *Tiles* is kept, with no rectangles. Where a *Layer* has no *Tile*, as in
the free area of a die, nothing is drawn: a gap in the floorplan stays a gap.

# Errors
- `DimensionMismatch` if `regions`, `codes` and `leaves`, where given, differ in length.
- `ArgumentError` naming the *Tile* if a code is not a position in `layers`.

# Examples
```jldoctest
julia> using CalvanaEngine.Geometry: AARect, AARegion

julia> regions = [
           AARegion([AARect(0, 0, 2, 1), AARect(0, 1, 1, 2)]),  # an L shape
           AARegion(AARect(2, 0, 4, 2)),
           AARegion(AARect(0, 0, 4, 2)),
       ];

julia> layers = [
           (name=:DIE, bottom=0.0, thickness=0.7, fixed=false),
           (name=:AMBIENT, bottom=0.7, thickness=1.0, fixed=true),
       ];

julia> die, ambient = stack_geometry(regions, [1, 1, 2], layers);

julia> die.tiles  # the L-shaped Tile 1 is two rectangles
3-element Vector{Int64}:
 1
 1
 2

julia> ambient.fixed
true
```
"""
function stack_geometry(
    regions::AbstractVector{AARegion},
    codes::AbstractVector{<:Integer},
    layers::AbstractVector{<:NamedTuple};
    leaves::Union{AbstractVector,Nothing}=nothing,
)
    length(regions) == length(codes) || throw(
        DimensionMismatch(
            "$(length(regions)) Tile regions but $(length(codes)) Layer codes; " *
            "expected one code for each Tile",
        ),
    )
    leaves === nothing ||
        length(leaves) == length(regions) ||
        throw(
            DimensionMismatch(
                "$(length(regions)) Tile regions but $(length(leaves)) Leaf paths; " *
                "expected one path, or nothing, for each Tile",
            ),
        )
    for (tile, code) in pairs(codes)
        checkbounds(Bool, layers, code) || throw(
            ArgumentError(
                "Tile $tile has Layer code $code, but there are $(length(layers)) " *
                "Layers; " *
                "expected a code in 1:$(length(layers))",
            ),
        )
    end
    geometry = [
        LayerGeometry(
            entry.name,
            entry.bottom,
            entry.thickness,
            entry.fixed,
            AARect[],
            Int[],
            Union{String,Nothing}[],
        ) for entry in layers
    ]
    for (tile, (region, code)) in enumerate(zip(regions, codes))
        target = geometry[code]
        leaf =
            leaves === nothing || leaves[tile] === nothing ? nothing : string(leaves[tile])
        for rect in shapes(region)
            push!(target.rects, rect)
            push!(target.tiles, tile)
            push!(target.leaves, leaf)
        end
    end
    return geometry
end

"""
    stack_geometry(chip::CompiledChip, catalog::CompiledCatalog) -> Vector{LayerGeometry}

Group the *Tiles* of a compiled chip by *Layer*, lowest *Layer* first, as the boxes a 3D
view draws. `chip` and `catalog` are what `compile_chip` returns. A *Layer* is `fixed` where
its *Material*'s density or specific heat is infinite, and each *Tile* carries its *Leaf*'s
path.

!!! note "Layers side by side are drawn stacked"
    `bottom` is measured from the lowest *Layer*'s bottom face, not from the *Datum*, and
    each *Layer* sits on top of the *Layer* coded below it, so two *Layers* side by side at
    one *Elevation* are drawn one above the other.

# Examples
```jldoctest
julia> using CalvanaEngine: compile_chip, parse_config, parse_floorplan

julia> description = parse_config(\"\"\"
       vocabulary: {voltage_domains: [VDD], clock_domains: [CLK], power_models: [default]}
       materials:
         silicon: {conductivity: 150, density: 2330, specific_heat: 700}
         copper: {conductivity: 400, density: 8960, specific_heat: 385}
         air: {conductivity: 1000, density: .inf, specific_heat: .inf}
       stack:
         - {layer: DIE, material: silicon, thickness: 0.7, datum: true}
         - {layer: SINK, material: copper, thickness: 5, on: DIE}
         - {layer: AMBIENT, material: air, thickness: 1, on: SINK}
       voltage_domains: {VDD: "**"}
       clock_domains: {CLK: "**"}
       power_models: {default: "**"}
       tree:
         - socket: S0
           contains: [{block: CORE_0}, {block: CORE_1}]
       \"\"\");

julia> floorplan = parse_floorplan(\"\"\"
       floorplan:
         - {layer: AMBIENT, extent: [0, 0, 20, 10]}
         - {layer: SINK, extent: [0, 0, 20, 10], subdivision: grid_2x2}
         - layer: DIE
           extent: [0, 0, 20, 10]
           contains:
             - {path: /S0/CORE_0, footprint: [1, 1, 5, 7]}
             - {path: /S0/CORE_1, footprint: [6, 1, 10, 7]}
       \"\"\");

julia> (; chip, catalog) = compile_chip(description, floorplan);

julia> stack = stack_geometry(chip, catalog);

julia> [geometry.name for geometry in stack]
3-element Vector{Symbol}:
 :DIE
 :SINK
 :AMBIENT

julia> [geometry.bottom for geometry in stack]
3-element Vector{Float64}:
 0.0
 0.7
 5.7

julia> last(stack).fixed  # the ambient air
true
```
"""
function stack_geometry(chip::CompiledChip, catalog::CompiledCatalog)
    (; names, bottoms) = _to_be_deleted_layer_names_and_bottoms(chip, catalog)
    layers = map(eachindex(names)) do code
        (; thickness, density, specific_heat) = layer_properties(chip, code)
        fixed = isinf(density) || isinf(specific_heat)
        return (; name=names[code], bottom=bottoms[code], thickness, fixed)
    end
    codes = [layer(chip, tile) for tile in 1:ntiles(chip)]
    leaves = [leafpath(catalog, tile) for tile in 1:ntiles(chip)]
    return stack_geometry(regions(chip), codes, layers; leaves)
end

# A placeholder, to be deleted once the engine publishes each Layer's Elevation and names a
# Layer by its code; `stack_geometry` then reads those instead. Until then it works them out
# of the compiled chip alone, which is exact for a stack where each Layer rests on the one
# coded just below it, and wrong in three cases: two Layers side by side at one Elevation
# are stacked instead; Elevations are measured from the lowest Layer rather than from the
# Datum; and a Layer with no Tiles above the highest code a Tile carries is not counted.
"""
    _to_be_deleted_layer_names_and_bottoms(chip, catalog)
        -> @NamedTuple{names::Vector{Symbol}, bottoms::Vector{Float64}}

Return each *Layer*'s name and the *Elevation* of its bottom face, by code, as far as the
compiled chip shows them. A *Layer* with no *Tiles* is named by its code.
"""
function _to_be_deleted_layer_names_and_bottoms(
    chip::CompiledChip, catalog::CompiledCatalog
)
    count = maximum(tile -> layer(chip, tile), 1:ntiles(chip); init=0)
    names = [Symbol("layer ", code) for code in 1:count]
    for tile in 1:ntiles(chip)
        names[layer(chip, tile)] = layername(catalog, tile)
    end
    thickness = [layer_properties(chip, code).thickness for code in 1:count]
    bottoms = cumsum([0.0; thickness[1:(end - 1)]])
    return (; names, bottoms)
end

"""
    _tile_label(geometry::LayerGeometry, box::Integer, values, quantity) -> String

Return what hovering the `box`-th rectangle of `geometry` shows: its *Tile*'s number, its
*Layer*, its *Leaf*, and its value where `values`, one per *Tile*, is not `nothing`, named
and in the unit of `quantity` where it is a [`Quantity`](@ref).
"""
function _tile_label(geometry::LayerGeometry, box::Integer, values, quantity)
    tile = geometry.tiles[box]
    leaf = something(geometry.leaves[box], "no Leaf")
    label = "Tile $tile, $(geometry.name)\n$leaf"
    values === nothing && return label
    value = values[tile]
    name = quantity === nothing ? "value" : quantity.label
    isnan(value) && return label * "\n" * name * " none"
    shown = string(round(value; sigdigits=4))
    return label *
           "\n" *
           name *
           " " *
           shown *
           (quantity === nothing ? "" : " " * quantity.unit)
end
