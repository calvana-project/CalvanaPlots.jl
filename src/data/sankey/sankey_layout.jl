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
    _sankey_layout(sources, targets, weights; order=:given, gaps=0.5)
        -> @NamedTuple{names::Vector{String}, columns::Vector{Int},
                       inflow::Vector{Float64}, outflow::Vector{Float64},
                       tops::Vector{Float64}, ribbons::Vector{<:NamedTuple}}

Return where a Sankey diagram of the links from `sources[k]` to `targets[k]`, each carrying
`weights[k]`, draws its bars and ribbons, in the weights' own unit up and in columns across.
Each column holds bars, one per name, and a gap kept for each link that crosses it without
stopping, a *pass*, so that no ribbon is drawn over a bar. The names are numbered first, in
the order they first appear among the links drawn, written as [`_link_name`](@ref) writes
them; the passes after them.

- `names`, each name once;
- `columns`, the column of each name and each pass, from 0: a name nothing flows into in
  column 0, any other one column right of the furthest name flowing into it; a link's
  passes in the columns between its two ends;
- `inflow` and `outflow`, what flows into each and out of it, a pass's both its link's
  weight;
- `tops`, the top of each bar and pass: each column's stacked top first in its `order`, a
  pass after the names of its column where the order is `:given`, each in a slot as long as
  the larger of its in- and out-flow, a gap between two, and each column centred on 0. The
  gap is the same in every column: the gaps of the column with the most slots together take
  `gaps` of the longest column's length;
- `ribbons`, each stretch of a link from one column to the next: its `source` and `target`,
  by number, the names its link leaves and reaches, `origin` and `ending`, its `weight`, and
  where it leaves the source's slot, `from`, and reaches the
  target's, `to`, each the top of the ribbon. A slot's ribbons are stacked from its top in
  the order of the middle of the slot at their other end, top first, so that a ribbon leaves
  from the side facing where it goes.

A link whose weight is zero is not drawn, and a name only such links have is left out.

# Errors

- `DimensionMismatch` for `targets` or `weights` with not one per source.
- `ArgumentError` for a weight that is negative or not finite, which no flow is, and which
  left out would make a bar a sum short of a part, unmarked; for links that go round in a
  cycle, a name flowing back into itself, which no order of columns draws; and for an
  `order` that is neither `:given` nor `:fewer_crossings`.
"""
function _sankey_layout(sources, targets, weights; order=:given, gaps=0.5)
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
        isfinite(weight) && weight >= 0 || throw(
            ArgumentError(
                "the weight of link $k, $(_link_name(sources[k])) to " *
                "$(_link_name(targets[k])), is $weight; a flow is a finite number, zero " *
                "or more",
            ),
        )
    end
    kept = [k for k in eachindex(weights) if weights[k] > 0]
    from = String[_link_name(sources[k]) for k in kept]
    to = String[_link_name(targets[k]) for k in kept]
    flows = Float64[weights[k] for k in kept]
    names = unique([name for pair in zip(from, to) for name in pair])
    number = Dict(name => k for (k, name) in enumerate(names))
    links = [(number[a], number[b]) for (a, b) in zip(from, to)]
    columns = _sankey_columns(links, names)
    # Each link longer than one column is cut into stretches of one, through a pass in each
    # column it crosses: the virtual nodes of layered-graph drawing.
    pairs, weights_of, origins, ends = Tuple{Int,Int}[], Float64[], Int[], Int[]
    for ((a, b), flow) in zip(links, flows)
        previous = a
        for column in (columns[a] + 1):(columns[b] - 1)
            push!(columns, column)
            push!(pairs, (previous, length(columns)))
            push!(weights_of, flow)
            push!(origins, a)
            push!(ends, b)
            previous = length(columns)
        end
        push!(pairs, (previous, b))
        push!(weights_of, flow)
        push!(origins, a)
        push!(ends, b)
    end
    nodes = length(columns)
    inflow, outflow = zeros(nodes), zeros(nodes)
    for ((a, b), flow) in zip(pairs, weights_of)
        outflow[a] += flow
        inflow[b] += flow
    end
    lengths = max.(inflow, outflow)
    stacks = [findall(==(column), columns) for column in 0:maximum(columns; init=-1)]
    order === :fewer_crossings && _fewer_crossings!(stacks, columns, pairs, weights_of)
    longest = maximum((sum(lengths[stack]) for stack in stacks); init=0.0)
    most = maximum(length, stacks; init=1)
    gap = most > 1 ? gaps * longest / (most - 1) : 0.0
    tops = zeros(nodes)
    for stack in stacks
        top = (sum(lengths[stack]) + gap * (length(stack) - 1)) / 2
        for node in stack
            tops[node] = top
            top -= lengths[node] + gap
        end
    end
    ribbons = _sankey_ribbons(pairs, weights_of, origins, ends, tops, lengths)
    return (; names, columns, inflow, outflow, tops, ribbons)
end

"""
    _sankey_columns(pairs::Vector{Tuple{Int,Int}}, names) -> Vector{Int}

Return each name's column, from 0: 0 for a name nothing flows into, and otherwise one more
than the furthest column of a name flowing into it, so the longest path of links before it.
Throws `ArgumentError` for links that go round in a cycle, naming the names on a cycle, or
on a path from one cycle to another.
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
    placed == length(names) && return columns
    # What Kahn's order could not place is a cycle and what follows it; dropping, again and
    # again, each name that flows into none of the rest leaves the names on a cycle.
    left = Set(findall(>(0), waiting))
    while true
        stuck = [n for n in left if !any(a == n && b in left for (a, b) in pairs)]
        isempty(stuck) && break
        setdiff!(left, stuck)
    end
    return throw(
        ArgumentError(
            "the links go round in a cycle through " *
            "$(join(repr.(names[sort!(collect(left))]), ", ")); a Sankey diagram draws " *
            "flows that only go forward",
        ),
    )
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
    _sankey_ribbons(pairs, flows, origins, ends, tops, lengths)
        -> Vector{@NamedTuple{source::Int, target::Int, origin::Int, ending::Int,
                              weight::Float64, from::Float64, to::Float64}}

Return each stretch of `pairs`, with the names its link leaves and reaches, `origins` and
`ends`, and the top of its
ribbon where it leaves its source's slot, `from`, and where it reaches its target's, `to`: a
slot's outgoing ribbons stacked down from its top in the order of their targets' middles,
highest first, and its incoming ones in the order of their sources' middles; two of the
same middle in the order of `pairs`.
"""
function _sankey_ribbons(pairs, flows, origins, ends, tops, lengths)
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
        (;
            source=a,
            target=b,
            origin=origins[k],
            ending=ends[k],
            weight=flows[k],
            from=from[k],
            to=to[k],
        ) for (k, (a, b)) in enumerate(pairs)
    ]
end
