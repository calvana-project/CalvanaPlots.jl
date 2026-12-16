# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The moments of a run a figure reads its values at, free of any plotting library: one set
# of words for every figure, each figure taking those that apply to what it draws.

"""
    _MOMENTS

The words for a moment of a run, each reducing every element's values over the run's
*Steps* to one:

- `:peak`, each element's largest value;
- `:trough`, each element's smallest value;
- `:average`, each element's mean;
- `:last`, each element's last value;
- `:total_peak`, every element at the *Step* where their total is largest, which only a
  quantity that adds up has.

A *Step*'s number, from 1, is a moment too.
"""
const _MOMENTS = (:peak, :trough, :average, :last, :total_peak)

"""
    _check_moment(moment, nsteps::Integer, quantity::Quantity)

Validate that `moment` is one of [`_MOMENTS`](@ref) or a *Step*'s number from 1 to `nsteps`
that `quantity` can be read at.

# Errors

`ArgumentError` for a run of no *Step*, which has no moment; a `moment` that is neither;
and `:total_peak` of a `quantity` that does not add up, such as a temperature, which has
no total.
"""
function _check_moment(moment, nsteps::Integer, quantity::Quantity)
    nsteps > 0 || throw(ArgumentError("the run has no Step, so no moment to read it at"))
    _check_total(moment, quantity)
    moment isa Integer && !(moment isa Bool) && (1 <= moment <= nsteps) && return nothing
    moment in _MOMENTS && return nothing
    return throw(
        ArgumentError(
            "moment is $(repr(moment)); expected " *
            "$(join(repr.(_MOMENTS), ", ")) or a Step's number from 1 to $nsteps",
        ),
    )
end

"""
    _check_total(moment, quantity::Quantity)

Throw `ArgumentError` for `moment` `:total_peak` of a `quantity` that does not add up, such
as a temperature, which has no total.
"""
function _check_total(moment, quantity::Quantity)
    moment === :total_peak && !quantity.additive || return nothing
    return throw(
        ArgumentError(
            "moment is :total_peak, but $(quantity.name) does not add up, so it has no " *
            "total; give :peak, :trough, :average, :last or a Step's number",
        ),
    )
end

"""
    _resolve_moment(moment, time, times::AbstractVector{<:Real})

Return the moment a caller asks for with exactly one of `moment` and `time`: `moment` as it
is given, or for `time`, in s, the number of the *Step* whose end in `times` is nearest to
it, the earlier of two equally near.

# Errors

`ArgumentError` for both or neither of `moment` and `time` given, for a `time` that is not
a finite real number, and for a `time` before the first *Step* ends or after the last.
"""
function _resolve_moment(moment, time, times::AbstractVector{<:Real})
    if moment === nothing && time === nothing
        throw(ArgumentError("give a moment or a time to read the run at"))
    elseif moment !== nothing && time !== nothing
        throw(
            ArgumentError(
                "give a moment or a time, not both: moment is $(repr(moment)) and time " *
                "is $(repr(time))",
            ),
        )
    end
    return time === nothing ? moment : _step_at(times, time)
end

"""
    _step_at(times::AbstractVector{<:Real}, time) -> Int

Return the number of the *Step* whose end in `times`, sorted, is nearest to `time`; between
two equally near, the earlier.

Throws `ArgumentError` for a `time` that is not a finite real number, and for one outside
`times`, before the first *Step* ends or after the last.
"""
function _step_at(times::AbstractVector{<:Real}, time)
    time isa Real && !(time isa Bool) && isfinite(time) ||
        throw(ArgumentError("time is $(repr(time)); expected a finite number of seconds"))
    if isempty(times) || !(first(times) <= time <= last(times))
        span = if isempty(times)
            "no Step"
        else
            "Steps ending from $(first(times)) to $(last(times)) s"
        end
        throw(ArgumentError("time is $time s, outside the run, which has $span"))
    end
    after = searchsortedfirst(times, time)
    after == firstindex(times) && return after
    before = after - 1
    # Nearest by distance; a tie goes to the earlier Step.
    return time - times[before] <= times[after] - time ? before : after
end

"""
    _moment_values(column, nsteps::Integer, moment) -> Vector{Float64}
    _moment_values(values::AbstractMatrix, moment) -> Vector{Float64}

Return each element's value at `moment`, one of [`_MOMENTS`](@ref) or a *Step*'s number,
from its values at each of `nsteps` *Steps*: `column(step)` returns every element's values
at a *Step*, or `values` holds them, one row per element and one column per *Step*.

A value that is not finite takes no part in `:peak`, `:trough`, `:average`, `:last` and the
total of `:total_peak`; an element with no finite value gives `NaN`. A *Step* given by
number, and the *Step* `:total_peak` finds, give their values as they are. Two *Steps* of
the same largest total give the earlier.

`column` is called once for a *Step* given by number, and otherwise once for each *Step*
and once more for `:total_peak`, so a column that is costly to compute is never held whole;
`nsteps` is at least 1.
`values` of no *Step* gives `NaN` for every element.
"""
function _moment_values(column, nsteps::Integer, moment)
    moment isa Integer && return Vector{Float64}(column(moment))
    moment === :total_peak &&
        return Vector{Float64}(column(_total_peak_step(column, nsteps)))
    combine = if moment === :peak
        max
    elseif moment === :trough
        min
    elseif moment === :average
        +
    else
        (_, value) -> value
    end
    found, counts = _fold_steps(column, nsteps, combine)
    moment === :average && (found ./= counts)
    return found
end
function _moment_values(values::AbstractMatrix, moment)
    size(values, 2) == 0 && return fill(NaN, size(values, 1))
    return _moment_values(step -> view(values, :, step), size(values, 2), moment)
end

"""
    _fold_steps(column, nsteps::Integer, combine) -> Tuple{Vector{Float64},Vector{Int}}

Return each element's finite values over the *Steps* folded by `combine`, the first taken
as it is, `NaN` where it has none, and how many finite values each had.
"""
function _fold_steps(column, nsteps::Integer, combine)
    first_column = column(1)
    found = fill(NaN, length(first_column))
    counts = zeros(Int, length(first_column))
    # One Step's column at a time, so that a run's values are read in the order a matrix
    # of one column per Step stores them, and a computed column is never held whole.
    for step in 1:nsteps
        values = step == 1 ? first_column : column(step)
        for (element, value) in zip(eachindex(found), values)
            isfinite(value) || continue
            found[element] = counts[element] == 0 ? value : combine(found[element], value)
            counts[element] += 1
        end
    end
    return found, counts
end

"""
    _total_peak_step(column, nsteps::Integer) -> Int

Return the number of the *Step* at which the total of every element's finite values is
largest, the earliest of several.
"""
function _total_peak_step(column, nsteps::Integer)
    best, largest = 1, -Inf
    for step in 1:nsteps
        total = sum(value for value in column(step) if isfinite(value); init=0.0)
        total > largest && ((best, largest) = (step, total))
    end
    return best
end
