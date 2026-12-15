# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# Where a sweep's line meets a limit, free of any plotting library.

"""
    _crossings(settings::AbstractVector{<:Real}, answers::AbstractVector{<:Real},
               limit::Real) -> Vector{Float64}

Return each setting at which the line through `answers`, one per run, against `settings`,
meets `limit`, in increasing order of setting. Between two runs on either side of the limit,
the setting is estimated by a straight line through the two; a run exactly on the limit is a
crossing at its own setting, once. A run whose setting or answer is not finite takes no
part, and the line is followed from the run before it to the run after. A `limit` that is
not finite has no crossing.
"""
function _crossings(
    settings::AbstractVector{<:Real}, answers::AbstractVector{<:Real}, limit::Real
)
    isfinite(limit) || return Float64[]
    runs = [
        run for
        run in sortperm(settings) if isfinite(settings[run]) && isfinite(answers[run])
    ]
    found = Float64[]
    for (k, run) in enumerate(runs)
        x, y = Float64(settings[run]), Float64(answers[run])
        if y == limit
            push!(found, x)
            continue
        end
        k == length(runs) && break
        next = runs[k + 1]
        x2, y2 = Float64(settings[next]), Float64(answers[next])
        # A run on the limit is counted by itself; only a strict change of side between two
        # runs off it is a crossing between them. Sides are compared, not the sign of a
        # product, which two tiny distances would round to zero.
        if y2 != limit && (y < limit) != (y2 < limit)
            push!(found, x + (limit - y) * (x2 - x) / (y2 - y))
        end
    end
    return found
end
