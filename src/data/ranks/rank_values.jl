# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# What a ranking of groups draws, free of any plotting library: each group's dots, the
# limits matched to its row, its margin, and the order of the rows.

"""
    _check_dots(dots, quantity::Quantity)

Validate that every dot of `dots` is a moment a run gives a group's line at, one of
[`_MOMENTS`](@ref), and one that `quantity` can be read at.

Throws `ArgumentError` for a dot that is not, naming those that are, and for
`:total_peak` of a `quantity` that does not add up.
"""
function _check_dots(dots, quantity::Quantity)
    for dot in dots
        dot in _MOMENTS || throw(
            ArgumentError(
                "a run's dots are $(join(repr.(_MOMENTS), ", ", " and ")), " *
                "not $(repr(dot))",
            ),
        )
        _check_total(dot, quantity)
    end
    return nothing
end

"""
    _run_rank_values(run::ChipRun, selection, quantity::Quantity, reduction, dots)
        -> @NamedTuple{names::Vector{String}, paths::Vector{String},
                       values::Matrix{Float64}}

Return the groups of `run` that `selection` names, or the *Nodes* that part the chip, with
their names and paths, and each group's `dots` from its line over the run's *Steps*, the
run's start left out, reduced as a `groupplot` reduces it: one row per group, one column per
dot, in the unit `quantity` is shown in, as [`_run_group_series`](@ref) converts it. Each
dot is a moment of [`_moment_values`](@ref): `:peak`, a line's largest value, and at
`:total_peak` every group at the *Step* where their total is largest.
"""
function _run_rank_values(run::ChipRun, selection, quantity::Quantity, reduction, dots)
    _check_dots(dots, quantity)
    (; members, names, paths) = _run_groups(run, selection)
    reduction = something(reduction, _default_reduction(quantity))
    series = _run_group_series(run, members, quantity, reduction, false)
    steps = (series.from_start ? 2 : 1):size(series.values, 2)
    lines = view(series.values, :, steps)
    values = Matrix{Float64}(undef, length(members), length(dots))
    for (column, dot) in enumerate(dots)
        values[:, column] = _moment_values(lines, dot)
    end
    return (; names, paths, values)
end

"""
    _row_limits(limits, names, paths, dots) -> Matrix{Float64}

Return each row's limit on each of `dots`, one row per name in `names`, `NaN` where it has
none. `limits` maps a name or a path to a `NamedTuple` of limits by dot, such as
`"/GPU" => (peak=95, average=85)`; a `*` in a key stands for any characters, `"/HBM*"`. A
key names a row by its name or its path. Where several keys name a row, an exact key wins
over a pattern, a longer key over a shorter one, and between two of the same length, the
first by its text. `nothing` gives no limits. A key that names no row, and a limit on a dot
that is not among `dots`, are warned about once each, since each is likely misspelt.

# Errors

`ArgumentError` for `limits` that are not a dictionary, a key that is not a name or a path,
limits of a key that are not a `NamedTuple`, and a limit that is not a number.
"""
_row_limits(::Nothing, names, paths, dots) = fill(NaN, length(names), length(dots))
function _row_limits(limits, names, paths, dots)
    return throw(
        ArgumentError(
            "limits are $(repr(limits)); expected a Dict from a row's name or path to " *
            "its limits by dot, such as Dict(\"/GPU\" => (peak=95,))",
        ),
    )
end
function _row_limits(limits::AbstractDict, names, paths, dots)
    keys_by_strength = _limit_keys(limits)
    for key in keys_by_strength
        _check_limit(key, limits[key], dots)
    end
    found = fill(NaN, length(names), length(dots))
    # A key names a row even where a stronger key wins it, and is then not warned about.
    naming = Set{String}()
    for row in eachindex(names)
        winner = nothing
        for key in keys_by_strength
            _name_matches(key, names[row]) || _name_matches(key, paths[row]) || continue
            push!(naming, key)
            winner === nothing && (winner = key)
        end
        winner === nothing && continue
        given = limits[winner]
        for (column, dot) in enumerate(dots)
            found[row, column] = Float64(get(given, dot, NaN))
        end
    end
    unused = setdiff(keys_by_strength, naming)
    isempty(unused) ||
        @warn "no row is named by the limits of $(join(repr.(sort!(unused)), ", "))"
    return found
end

"""
    _limit_keys(limits::AbstractDict) -> Vector{String}

Return the keys of `limits`, strongest first: an exact name before a pattern, a longer key
before a shorter one, and between two of the same length, the first by its text.

Throws `ArgumentError` for a key that is not a name or a path.
"""
function _limit_keys(limits::AbstractDict)::Vector{String}
    for key in keys(limits)
        key isa AbstractString || throw(
            ArgumentError(
                "a limit's key is $(repr(key)); expected a row's name or path, " *
                "such as \"/GPU\"",
            ),
        )
    end
    return sort!(
        String[String(key) for key in keys(limits)];
        by=key -> (occursin('*', key), -length(key), key),
    )
end

"""
    _check_limit(key, given, dots)

Throw `ArgumentError` where `given`, the limits of `key`, are not limits by dot, or one of
them is not a number, and warn of a limit on a dot that is not among `dots`.
"""
function _check_limit(key, given, dots)
    given isa NamedTuple || throw(
        ArgumentError(
            "the limits of $(repr(key)) are $(repr(given)); expected limits by dot, " *
            "such as (peak=95, average=85)",
        ),
    )
    for (dot, limit) in pairs(given)
        limit isa Real || throw(
            ArgumentError(
                "the limit of $(repr(key)) on $(repr(dot)) is $(repr(limit)); " *
                "expected a number",
            ),
        )
    end
    strays = setdiff(keys(given), dots)
    isempty(strays) ||
        @warn "the limits of $(repr(key)) name $(join(repr.(strays), ", ")), " *
            "no dot of $(join(repr.(dots), ", "))"
    return nothing
end

"""
    _name_matches(key::AbstractString, name::AbstractString) -> Bool

Return whether `key` names `name`: equal to it, or, where it holds a `*`, matching it with
each `*` standing for any characters.
"""
function _name_matches(key::AbstractString, name::AbstractString)
    occursin('*', key) || return key == name
    # Each part between stars is quoted, so that a dot or a bracket in a name is literal.
    pattern = join(("\\Q" * part * "\\E" for part in split(key, '*')), ".*")
    return occursin(Regex("^" * pattern * raw"$"), name)
end

"""
    _limit_side(dot::Symbol, worse::Symbol) -> Symbol

Return which side of a limit on `dot` lies past it: `:higher` for `:peak`, whose limit is a
ceiling, and `:lower` for `:trough`, whose limit is a floor, whatever the quantity; for any
other dot, the way the quantity is worse, `worse`, a quantity with no way that is worse,
`:none`, taken as worse higher.
"""
function _limit_side(dot::Symbol, worse::Symbol)
    dot === :peak && return :higher
    dot === :trough && return :lower
    return worse === :lower ? :lower : :higher
end

"""
    _row_margins(values::AbstractMatrix, limits::AbstractMatrix, dots, worse::Symbol)
        -> Vector{Float64}

Return each row's margin, the least room any of its dots leaves to its own limit, among the
dots with both a value and a limit; `Inf` for a row with none. The room is on the side of
the limit [`_limit_side`](@ref) gives the dot, of `dots`, one per column: below a `:peak`
limit, above a `:trough` limit, and for another dot below the limit, or above it where
`worse` is `:lower`.
"""
function _row_margins(values::AbstractMatrix, limits::AbstractMatrix, dots, worse::Symbol)
    sides = [_limit_side(dot, worse) for dot in dots]
    room(value, limit, side) = side === :lower ? value - limit : limit - value
    return [
        minimum(
            (
                room(values[row, dot], limits[row, dot], sides[dot]) for
                dot in axes(values, 2) if
                isfinite(limits[row, dot]) && isfinite(values[row, dot])
            );
            init=Inf,
        ) for row in axes(values, 1)
    ]
end

"""
    _rank_order(values, margins, dots, sort, worse::Symbol) -> Vector{Int}

Return the rows in the order they are drawn, top first: for `:margin`, the least margin
first; for a dot's name, the worst value of that dot first, the lowest where `worse` is
`:lower` and the highest otherwise; for `:given`, the order of the rows. A row with no value
for the sort goes last. Rows of equal rank keep their order.

Throws `ArgumentError` for a `sort` that is none of these.
"""
function _rank_order(values, margins, dots, sort, worse::Symbol)
    sort isa Symbol || throw(
        ArgumentError("sort is $(repr(sort)); expected :margin, :given or a dot's name")
    )
    sort === :given && return collect(axes(values, 1))
    sort === :margin && return sortperm(margins)
    column = findfirst(==(sort), dots)
    column === nothing && throw(
        ArgumentError(
            "sort is $(repr(sort)); expected :margin, :given or a dot, " *
            "$(join(repr.(dots), ", "))",
        ),
    )
    key = view(values, :, column)
    lower = worse === :lower
    # `Base.sort`, since `sort` here is the argument naming the order asked for. A row with
    # no value goes last with no flag of its own: `isless` puts `NaN` after every number.
    return Base.sort(axes(values, 1); by=row -> lower ? key[row] : -key[row])
end

"""
    _default_sort(limits, dots, worse::Symbol) -> Symbol

Return the order rows take where none is given: `:margin` where limits are given; `:given`
for a quantity with no way that is worse; otherwise `:peak` where it is a dot, and the first
dot where it is not.
"""
function _default_sort(limits, dots, worse::Symbol)
    limits === nothing || return :margin
    worse === :none && return :given
    return :peak in dots ? :peak : first(dots)
end

"""
    _gap_order(low::AbstractVector, high::AbstractVector) -> Vector{Int}

Return the rows of a tornado in the order they are drawn, top first: the widest gap between
`low` and `high` first, a row whose gap is not finite last. Rows of equal gap keep their
order.
"""
function _gap_order(low::AbstractVector, high::AbstractVector)
    # In `Float64`, so that the gap of unsigned answers does not wrap around.
    gap(row) = abs(Float64(high[row]) - Float64(low[row]))
    return sort(eachindex(low); by=row -> (!isfinite(gap(row)), -gap(row)))
end
