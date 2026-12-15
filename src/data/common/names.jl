# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The names a caller gives the things a figure draws, one each, free of any plotting
# library.

"""
    _given_names(names, count::Integer, kind::AbstractString) -> Vector{String}

Return the name of each of `count` things of a `kind`, such as `"group"` or `"run"`: `names`
as given, any collection of them, a tuple included, or `group 1`, `group 2`, … where it is
`nothing`.

Throws `DimensionMismatch` for names with not one per thing, and `ArgumentError` for a
single name, a string, where a collection of them is expected.
"""
function _given_names(::Nothing, count::Integer, kind::AbstractString)
    return ["$kind $k" for k in 1:count]
end
function _given_names(names::AbstractString, ::Integer, kind::AbstractString)
    return throw(
        ArgumentError(
            "names is $(repr(names)), a single name; expected one name per $kind, " *
            "such as [$(repr(names))]",
        ),
    )
end
function _given_names(names, count::Integer, kind::AbstractString)
    length(names) == count || throw(
        DimensionMismatch(
            "$(length(names)) names for $count $(kind)s; expected one name per $kind"
        ),
    )
    return String[string(name) for name in names]
end
