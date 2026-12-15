# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The trade-off between a gain and a cost over several runs, free of any plotting library:
# which way each is better, the runs no other run beats, and the staircase that joins them
# without claiming anything between two.

"""
    _better(quantity, default::Symbol) -> Symbol

Return which way of `quantity` is better, `:higher` or `:lower`: the opposite of the way its
`worse` names, and `default` for a quantity with no way worse, or `nothing`.
"""
_better(::Nothing, default::Symbol) = default
function _better(quantity::Quantity, default::Symbol)
    quantity.worse === :higher && return :lower
    quantity.worse === :lower && return :higher
    return default
end

"""
    _beats(gains, costs, a::Integer, b::Integer, gain_better::Symbol, cost_better::Symbol)
        -> Bool

Return whether run `a` beats run `b`: at least as good on its gain and on its cost, and
better on one, each better the way `gain_better` and `cost_better` say.
"""
function _beats(
    gains, costs, a::Integer, b::Integer, gain_better::Symbol, cost_better::Symbol
)
    # 1 where `a` is better, -1 where worse, 0 where equal. Compared with `<`, not `cmp`,
    # which orders -0.0 before 0.0 and would make one beat the other.
    order(x, y) = Int(x > y) - Int(x < y)
    better(x, y, way) = way === :higher ? order(x, y) : order(y, x)
    on_gain = better(gains[a], gains[b], gain_better)
    on_cost = better(costs[a], costs[b], cost_better)
    return on_gain >= 0 && on_cost >= 0 && (on_gain > 0 || on_cost > 0)
end

"""
    _pareto_front(gains, costs, eligible, gain_better::Symbol, cost_better::Symbol)
        -> Vector{Int}

Return the runs of the front: among the `eligible` runs, one flag per run, whose gain and
cost are both finite, those no other such run beats, as [`_beats`](@ref) says; in increasing
order of gain. Two runs of the same gain and cost beat neither, and are both on the front.
"""
function _pareto_front(gains, costs, eligible, gain_better::Symbol, cost_better::Symbol)
    pool = [
        run for run in eachindex(gains) if
        eligible[run] && isfinite(gains[run]) && isfinite(costs[run])
    ]
    front = [
        run for run in pool if
        !any(other -> _beats(gains, costs, other, run, gain_better, cost_better), pool)
    ]
    return sort!(front; by=run -> (gains[run], costs[run]))
end

"""
    _front_steps(gains, costs, front, gain_better::Symbol, cost_better::Symbol)
        -> Vector{NTuple{2,Float64}}

Return the points of a staircase through the runs of `front`, in its order: between two runs
in turn, a corner at the worse of their gains and the worse of their costs, the point both
reach. It bounds what the runs reach and claims nothing between two of them.
"""
function _front_steps(gains, costs, front, gain_better::Symbol, cost_better::Symbol)
    worse(x, y, way) = way === :higher ? min(x, y) : max(x, y)
    points = NTuple{2,Float64}[]
    for (k, run) in enumerate(front)
        if k > 1
            previous = front[k - 1]
            push!(
                points,
                (
                    worse(gains[previous], gains[run], gain_better),
                    worse(costs[previous], costs[run], cost_better),
                ),
            )
        end
        push!(points, (Float64(gains[run]), Float64(costs[run])))
    end
    return points
end

"""
    _over_limit(cost::Real, limit, cost_better::Symbol) -> Bool

Return whether `cost` is past `limit`, on the side that is worse; never for no limit,
`nothing`, or one that is not finite.
"""
_over_limit(::Real, ::Nothing, ::Symbol) = false
function _over_limit(cost::Real, limit::Real, cost_better::Symbol)
    isfinite(limit) || return false
    return cost_better === :lower ? cost > limit : cost < limit
end
