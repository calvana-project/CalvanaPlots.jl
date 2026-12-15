# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# Where a sweep's line meets a limit, free of any plotting library.

"""
    _crossings(settings::AbstractVector{<:Real}, answers::AbstractVector{<:Real},
               limit::Real; forward=identity, inverse=identity) -> Vector{Float64}

Return each setting at which the line through `answers`, one per run, against `settings`,
crosses `limit`, passing from one side of it to the other, in increasing order of setting.

- **Between two runs on either side**, the setting is estimated on the straight line between
  them as the axis draws it: in `forward` of the setting, then taken back by `inverse`, so
  that `forward=log10, inverse=exp10` follows a logarithmic axis.
- **A run exactly on the limit** is a crossing at its own setting where the line comes from
  one side and goes on to the other; several runs on the limit in a row are one crossing, at
  the first. A line that touches the limit and turns back, or starts or ends on it, does not
  cross it.
- A run whose setting or answer is not finite takes no part, and the line is followed from
  the run before it to the run after. A `limit` that is not finite has no crossing.
"""
function _crossings(
    settings::AbstractVector{<:Real},
    answers::AbstractVector{<:Real},
    limit::Real;
    forward=identity,
    inverse=identity,
)
    isfinite(limit) || return Float64[]
    runs = [
        run for
        run in sortperm(settings) if isfinite(settings[run]) && isfinite(answers[run])
    ]
    x(k) = Float64(settings[runs[k]])
    y(k) = Float64(answers[runs[k]])
    # Which side of the limit a run is on: -1 below, 1 above, 0 on it. Sides are compared,
    # not the sign of a product of two distances, which two tiny ones would round to zero;
    # and with `<`, not `cmp`, which puts -0.0 below a limit of 0.0.
    side(k) = Int(y(k) > limit) - Int(y(k) < limit)
    found = Float64[]
    k = 1
    while k <= length(runs)
        if side(k) == 0
            last_on = k
            while last_on < length(runs) && side(last_on + 1) == 0
                last_on += 1
            end
            before = k > 1 ? side(k - 1) : 0
            after = last_on < length(runs) ? side(last_on + 1) : 0
            before * after == -1 && push!(found, x(k))
            k = last_on + 1
            continue
        end
        if k < length(runs) && side(k) * side(k + 1) == -1
            a, b = forward(x(k)), forward(x(k + 1))
            push!(found, inverse(a + (limit - y(k)) * (b - a) / (y(k + 1) - y(k))))
        end
        k += 1
    end
    return found
end
