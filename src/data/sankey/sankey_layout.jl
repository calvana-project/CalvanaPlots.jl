# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# Where a Sankey diagram draws its bars and ribbons, free of any plotting library: each
# name's column and place in it, and where each link leaves its source's bar and reaches its
# target's.

"""
    _SANKEY_ORDERS

How the bars of one column of a Sankey diagram are ordered: `:given`, as their names first
appear in the links; `:fewer_crossings`, moved so that fewer ribbons cross.
"""
const _SANKEY_ORDERS = (:given, :fewer_crossings)

"""
    _sankey_layout(sources, targets, weights; order=:given, gap=0.1)
        -> @NamedTuple{names::Vector{String}, columns::Vector{Int},
                       inflow::Vector{Float64}, outflow::Vector{Float64},
                       tops::Vector{Float64}, links::Vector{...}}

Return where a Sankey diagram of the links from `sources[k]` to `targets[k]`, each carrying
`weights[k]`, draws its bars and ribbons, in the weights' own unit up and in columns across:

- `names`, each name once, in the order it first appears among the links drawn, written as
  [`_link_name`](@ref) writes it;
- `columns`, each name's column from 0: a name nothing flows into in column 0, any other one
  column right of the furthest name that flows into it;
- `inflow` and `outflow`, what flows into each name and out of it;
- `tops`, the top of each name's bar: each column's bars stacked top first in its `order`,
  each in a slot as long as the larger of its in- and out-flow, `gap` of the longest
  column's length between two, and each column centred on 0;
- `links`, each link drawn: its `source` and `target`, by number in `names`, its `weight`,
  and where its ribbon leaves the source's bar, `from`, and reaches the target's, `to`,
  each the top of the ribbon. A bar's ribbons are stacked from its top in the order of the
  height of the bar at their other end, top first, so that a ribbon leaves from the side
  facing where it goes.

A link whose weight is zero or not finite is not drawn, and a name only such links have is
left out.

# Errors

- `DimensionMismatch` for `targets` or `weights` with not one per source.
- `ArgumentError` for a negative weight, which no flow is; for links that go round in a
  cycle, a name flowing back into itself, which no order of columns draws; and for an
  `order` that is neither `:given` nor `:fewer_crossings`.
"""
function _sankey_layout(sources, targets, weights; order=:given, gap=0.1)
    length(targets) == length(sources) == length(weights) || throw(
        DimensionMismatch(
            "$(length(sources)) sources, $(length(targets)) targets and " *
            "$(length(weights)) weights; expected one of each per link",
        ),
    )
    order in _SANKEY_ORDERS || throw(
        ArgumentError(
            "order is $(repr(order)); expected $(join(repr.(_SANKEY_ORDERS), " or "))"
        ),
    )
    for (k, weight) in enumerate(weights)
        weight < 0 && throw(
            ArgumentError(
                "the weight of link $k, $(_link_name(sources[k])) to " *
                "$(_link_name(targets[k])), is $weight; a flow is never negative",
            ),
        )
    end
    kept = [k for k in eachindex(weights) if isfinite(weights[k]) && weights[k] > 0]
    from = String[_link_name(sources[k]) for k in kept]
    to = String[_link_name(targets[k]) for k in kept]
    flows = Float64[weights[k] for k in kept]
    names = unique([name for pair in zip(from, to) for name in pair])
    number = Dict(name => k for (k, name) in enumerate(names))
    pairs = [(number[a], number[b]) for (a, b) in zip(from, to)]
    columns = _sankey_columns(pairs, names)
    inflow, outflow = zeros(length(names)), zeros(length(names))
    for ((a, b), flow) in zip(pairs, flows)
        outflow[a] += flow
        inflow[b] += flow
    end
    lengths = max.(inflow, outflow)
    stacks = [findall(==(column), columns) for column in 0:maximum(columns; init=-1)]
    order === :fewer_crossings && _fewer_crossings!(stacks, columns, pairs, flows)
    longest = maximum((sum(lengths[stack]) for stack in stacks); init=0.0)
    tops = zeros(length(names))
    for stack in stacks
        extent = sum(lengths[stack]) + gap * longest * (length(stack) - 1)
        top = extent / 2
        for name in stack
            tops[name] = top
            top -= lengths[name] + gap * longest
        end
    end
    links = _sankey_ribbons(pairs, flows, tops, lengths)
    return (; names, columns, inflow, outflow, tops, links)
end

"""
    _sankey_columns(pairs::Vector{Tuple{Int,Int}}, names) -> Vector{Int}

Return each name's column, from 0: 0 for a name nothing flows into, and otherwise one more
than the furthest column of a name flowing into it, so the longest path of links before it.
Throws `ArgumentError` for links that go round in a cycle, naming the names on it.
"""
function _sankey_columns(pairs::Vector{Tuple{Int,Int}}, names)
    # Kahn's order: a name is placed once every name flowing into it is.
    waiting = zeros(Int, length(names))
    for (_, b) in pairs
        waiting[b] += 1
    end
    columns = zeros(Int, length(names))
    ready = findall(iszero, waiting)
    placed = 0
    while !isempty(ready)
        a = popfirst!(ready)
        placed += 1
        for (source, target) in pairs
            source == a || continue
            columns[target] = max(columns[target], columns[a] + 1)
            waiting[target] -= 1
            waiting[target] == 0 && push!(ready, target)
        end
    end
    placed == length(names) || throw(
        ArgumentError(
            "the links go round in a cycle through " *
            "$(join(repr.(names[waiting .> 0]), ", ")); a Sankey diagram draws flows that " *
            "only go forward",
        ),
    )
    return columns
end

"""
    _SANKEY_SWEEPS

How many times the bars are moved across the columns and back, each sweep moving every
column's bars once, when `order` is `:fewer_crossings`.
"""
const _SANKEY_SWEEPS = 4

"""
    _fewer_crossings!(stacks, columns, pairs, flows)

Reorder the bars of each column of `stacks`, top first, so that fewer ribbons cross, by the
barycentre heuristic of Sugiyama, Tagawa and Toda (1981): each bar moves to the mean place,
weighted by flow, of the bars it is linked to in the column before, sweeping left to right,
then of those in the column after, sweeping back, [`_SANKEY_SWEEPS`](@ref) times. A bar
linked to none in the column it is ordered by keeps its place; ties keep their order.
"""
function _fewer_crossings!(stacks, columns, pairs, flows)
    place = zeros(length(columns))
    function rank!()
        for stack in stacks, (k, name) in enumerate(stack)
            place[name] = k
        end
    end
    function sort_by!(stack, neighbour)
        centre = map(stack) do name
            weight, total = 0.0, 0.0
            for ((a, b), flow) in zip(pairs, flows)
                other = neighbour(a, b, name)
                other === nothing && continue
                weight += flow
                total += flow * place[other]
            end
            return weight > 0 ? total / weight : place[name]
        end
        permute!(stack, sortperm(centre))
        return nothing
    end
    rank!()
    for _ in 1:_SANKEY_SWEEPS
        for stack in stacks[2:end]
            sort_by!(
                stack,
                (a, b, name) -> b == name && columns[a] == columns[name] - 1 ? a : nothing,
            )
            rank!()
        end
        for stack in reverse(stacks[1:(end - 1)])
            sort_by!(
                stack,
                (a, b, name) -> a == name && columns[b] == columns[name] + 1 ? b : nothing,
            )
            rank!()
        end
    end
    return stacks
end

"""
    _sankey_ribbons(pairs, flows, tops, lengths)
        -> Vector{@NamedTuple{source::Int, target::Int, weight::Float64,
                              from::Float64, to::Float64}}

Return each link with the top of its ribbon where it leaves its source's bar, `from`, and
where it reaches its target's, `to`: a bar's outgoing ribbons stacked down from its top in
the order of their targets' middles, highest first, and its incoming ones in the order of
their sources' middles, in the order the links are given.
"""
function _sankey_ribbons(pairs, flows, tops, lengths)
    middle(name) = tops[name] - lengths[name] / 2
    from, to = zeros(length(pairs)), zeros(length(pairs))
    for name in eachindex(tops)
        out = [k for (k, (a, _)) in enumerate(pairs) if a == name]
        into = [k for (k, (_, b)) in enumerate(pairs) if b == name]
        y = tops[name]
        for k in sort(out; by=k -> -middle(pairs[k][2]))
            from[k] = y
            y -= flows[k]
        end
        y = tops[name]
        for k in sort(into; by=k -> -middle(pairs[k][1]))
            to[k] = y
            y -= flows[k]
        end
    end
    return [
        (; source=a, target=b, weight=flows[k], from=from[k], to=to[k]) for
        (k, (a, b)) in enumerate(pairs)
    ]
end
