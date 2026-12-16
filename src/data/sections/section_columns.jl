# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# A column through a chip's stack, free of any plotting library: a region seen from above,
# projected through every Layer, and each Layer's value over it. The value is the mean of
# the Tiles the region crosses, weighted by the Area each shares with it: a Tile's value is
# one number spread over the Tile, so this is the exact mean of that patchwork over the
# region, and cutting a Layer finer changes it only by the finer detail it shows. Following
# the vertical links from the region's Tiles instead would widen the column at each Layer
# by however that Layer is cut.

"""
    _column_values(stack::AbstractVector{LayerGeometry}, values::AbstractVector{<:Real},
                   region::Union{AARegion,Nothing}) -> Vector{Float64}

Return each *Layer*'s value in a column, by position in `stack`: the mean of `values`, one
per *Tile*, over the *Tiles* of the *Layer* that `region` crosses, each weighted by the
*Area* it shares with `region`. `region` `nothing` takes the whole *Layer*, each *Tile*
weighted by its *Area*. A *Tile* whose value is `NaN` is left out; a *Layer* with nothing
left gets `NaN`.
"""
function _column_values(
    stack::AbstractVector{LayerGeometry},
    values::AbstractVector{<:Real},
    region::Union{AARegion,Nothing},
)
    return map(stack) do geometry
        total, weight = 0.0, 0.0
        for (rect, tile) in zip(geometry.rects, geometry.tiles)
            value = values[tile]
            isnan(value) && continue
            shared =
                region === nothing ? area(rect) : area(intersect(AARegion(rect), region))
            # A Tile the region misses takes no part, even with an infinite value, which
            # would make its zero weight a NaN.
            iszero(shared) && continue
            total += shared * value
            weight += shared
        end
        return weight > 0 ? total / weight : NaN
    end
end

"""
    _column_region(stack::AbstractVector{LayerGeometry}, tiles) -> AARegion

Return the region the *Tiles* numbered in `tiles` cover, seen from above: every rectangle of
each, on whichever *Layer* it is.
"""
function _column_region(stack::AbstractVector{LayerGeometry}, tiles)
    wanted = Set(tiles)
    rects = AARect[
        rect for geometry in stack for
        (rect, tile) in zip(geometry.rects, geometry.tiles) if tile in wanted
    ]
    return AARegion(rects)
end

"""
    _hottest_tile(stack::AbstractVector{LayerGeometry}, values::AbstractVector{<:Real})
        -> Int

Return the *Tile* of largest value among those not held at a fixed temperature, `NaN`
values left out; of several with that value, the first in `stack`'s order.

Throws `ArgumentError` where no such *Tile* has a value.
"""
function _hottest_tile(stack::AbstractVector{LayerGeometry}, values::AbstractVector{<:Real})
    hottest, largest = 0, -Inf
    for geometry in stack
        geometry.fixed && continue
        for tile in geometry.tiles
            value = values[tile]
            if !isnan(value) && value > largest
                hottest, largest = tile, value
            end
        end
    end
    hottest == 0 && throw(
        ArgumentError(
            "no Tile off the Layers held at a fixed temperature has a value, " *
            "so none is the hottest",
        ),
    )
    return hottest
end

"""
    _section_profiles(stack::AbstractVector{LayerGeometry}, values::AbstractVector{<:Real},
                      columns, catalog) -> Vector{Pair{String,Vector{Float64}}}

Return a profile for each of `columns`, its name paired with each *Layer*'s value, as
[`_column_values`](@ref) gives them from `values`, one per *Tile*:

- `:average`, each *Layer*'s mean over all its *Tiles*, named `average`;
- `:hottest`, the column above the *Tile* of largest value off the *Layers* held at a fixed
  temperature, named by it, such as `hottest, /GPU on DIE (Tile 12)`;
- a *Tile*'s number, a path such as `"/GPU/SM0"`, or a domain, the column above the *Tiles*
  it names, named as written;
- a vector of these, one profile for each, in its order.

`catalog` finds the *Tiles* of a path or a domain, and is `nothing` where there is none.

Throws `ArgumentError` for an empty `columns`, and for a column naming no *Tile*.
"""
function _section_profiles(
    stack::AbstractVector{LayerGeometry}, values::AbstractVector{<:Real}, columns, catalog
)
    items = columns isa AbstractVector ? columns : [columns]
    isempty(items) && throw(
        ArgumentError(
            "columns is empty; expected :average, :hottest, a Tile, a path or a domain, " *
            "or a vector of them",
        ),
    )
    return [_section_profile(stack, values, item, catalog) for item in items]
end

"""
    _section_profile(stack, values, column, catalog) -> Pair{String,Vector{Float64}}

Return one column's profile, its name paired with each *Layer*'s value: the method for one
item of [`_section_profiles`](@ref)' `columns`.
"""
function _section_profile(stack, values, column::Symbol, catalog)
    column === :average && return "average" => _column_values(stack, values, nothing)
    column === :hottest || throw(
        ArgumentError(
            "column is $(repr(column)); expected :average, :hottest, a Tile, a path or " *
            "a domain",
        ),
    )
    tile = _hottest_tile(stack, values)
    region = _column_region(stack, (tile,))
    return "hottest, $(_group_name(catalog, tile))" => _column_values(stack, values, region)
end
function _section_profile(stack, values, column, catalog)
    tiles = _group_tiles(catalog, column)
    isempty(tiles) &&
        throw(ArgumentError("the column $(repr(column)) names no Tile, so has no region"))
    _check_tile_numbers(tiles, length(values))
    region = _column_region(stack, tiles)
    return _group_name(catalog, column) => _column_values(stack, values, region)
end
