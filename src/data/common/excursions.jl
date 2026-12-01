# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# A line's excursions over a limit, free of any plotting library, counted with two levels:
# the limit, and a re-arm level a gate inside it. One method under several names: ASTM
# E1049's level-crossing counting with a secondary level, the upcrossings of an interval in
# rainflow theory, a Schmitt trigger, a thermal trip point with hysteresis, and the two
# thresholds of extreme-value declustering. A line wobbling at its limit counts once, not
# once per wobble.

"""
    _EXCURSION_CONVENTIONS

The conventions [`_excursions`](@ref) follows at the run's edges and at the limit, where no
method decides and a choice has to be made; each is a keyword of `_excursions`, whose
default is here:

- `strict`: a value is over the limit when strictly beyond it, `true`; at it counts too
  where `false`.
- `armed_at_start`: the count starts armed, so a line starting between the re-arm level and
  the limit has its first crossing counted.
- `count_start_over`: a line already over the limit at the run's start is an excursion,
  from the start.
- `count_open_end`: an excursion still open at the run's end is counted, up to the end.
"""
const _EXCURSION_CONVENTIONS = (;
    strict=true, armed_at_start=true, count_start_over=true, count_open_end=true
)

"""
    _excursions(edges::AbstractVector, line::AbstractVector, limit::Real, gate::Real,
                band::Real, worse::Symbol; strict, armed_at_start, count_start_over,
                count_open_end)
        -> @NamedTuple{start::Vector{Float64}, stop::Vector{Float64},
                       rise::Vector{Float64}, time_over::Float64}

Return the excursions of `line` over `limit`, its value at the end of each *Step* `k`, from
`edges[k]` to `edges[k + 1]`. Over is above the limit, or below it where `worse` is
`:lower`; `gate` and `band` are distances inside the limit, in the unit of `line`.

- **An excursion** begins at a *Step* over the limit while the count is armed, and ends at
  the first *Step* the line returns past the re-arm level, `gate` inside the limit, which
  arms the count again: so a line wobbling at its limit makes one excursion, not one per
  wobble. `start` and `stop` hold each excursion's interval, from the start of its first
  *Step* over to the start of the *Step* that re-arms, or the run's end.
- **The rise** of each excursion is the time from the end of the last *Step* the line stood
  `band` or more inside the limit to the end of its first *Step* over, `NaN` where it did
  not stand that far inside since the excursion before.
- **The time over** is the time of every *Step* over the limit, the dips within the gate
  left out.

A value that is not finite is skipped, as if the *Step* were not there: the run's start, for
the conventions, is its first *Step* with a value.

The keywords are the conventions at the run's edges and at the limit, their defaults those
of [`_EXCURSION_CONVENTIONS`](@ref).

Throws `DimensionMismatch` for `edges` with not one more value than `line`.
"""
function _excursions(
    edges::AbstractVector,
    line::AbstractVector,
    limit::Real,
    gate::Real,
    band::Real,
    worse::Symbol;
    strict::Bool=_EXCURSION_CONVENTIONS.strict,
    armed_at_start::Bool=_EXCURSION_CONVENTIONS.armed_at_start,
    count_start_over::Bool=_EXCURSION_CONVENTIONS.count_start_over,
    count_open_end::Bool=_EXCURSION_CONVENTIONS.count_open_end,
)
    length(edges) == length(line) + 1 || throw(
        DimensionMismatch(
            "$(length(edges)) edges for $(length(line)) Steps; expected one more edge " *
            "than Steps, the start of each Step and the end of the last",
        ),
    )
    # A distance inside the limit, measured the way the quantity gets worse.
    inside(value) = worse === :lower ? value - limit : limit - value
    over(value) = strict ? inside(value) < 0 : inside(value) <= 0
    start, stop, rise = Float64[], Float64[], Float64[]
    time_over = 0.0
    armed = armed_at_start
    opened = 0          # the first Step of the excursion open, 0 where none is
    stood_back = 0      # the last Step the line stood `band` inside, since an excursion
    at_start = true     # the run starts at its first Step with a value
    for (step, value) in enumerate(line)
        isfinite(value) || continue
        starting, at_start = at_start, false
        over(value) && (time_over += edges[step + 1] - edges[step])
        if opened == 0
            inside(value) >= band && (stood_back = step)
            inside(value) > gate && (armed = true)
            if over(value)
                if starting && !count_start_over
                    # Over from the start and not counted: the line has to re-arm first.
                    armed = false
                elseif armed || starting
                    opened = step
                    armed = false
                    push!(
                        rise,
                        stood_back == 0 ? NaN : edges[step + 1] - edges[stood_back + 1],
                    )
                end
            end
        elseif inside(value) > gate
            push!(start, edges[opened])
            push!(stop, edges[step])
            opened, armed, stood_back = 0, true, 0
            inside(value) >= band && (stood_back = step)
        end
    end
    if opened != 0
        if count_open_end
            push!(start, edges[opened])
            push!(stop, edges[end])
        else
            pop!(rise)
        end
    end
    return (; start, stop, rise, time_over)
end

"""
    _check_conventions(conventions)

Throw `ArgumentError` for a name in `conventions` that is none of
[`_EXCURSION_CONVENTIONS`](@ref)'s, listing those.
"""
function _check_conventions(conventions)
    for name in keys(conventions)
        haskey(_EXCURSION_CONVENTIONS, name) || throw(
            ArgumentError(
                "no convention named $(repr(name)); expected one of " *
                "$(join(repr.(keys(_EXCURSION_CONVENTIONS)), ", "))",
            ),
        )
    end
    return nothing
end
