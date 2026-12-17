# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The style: every figure's look, kept in one place, so that a change made here reaches
# every figure. It holds plain values (numbers, names of colours and colormaps, colours
# written as hex strings), free of any plotting library; `makie_style.jl` turns them into
# Makie's.

"""
    _STYLE

The look of every figure:

- `quantities`, how each standard quantity looks, by the quantity's name, and a length's:
  its fixed colour `range`, in the engine's unit, or `nothing` to take the range from the
  values; its `colormap`; its `centre`, a value the range is kept symmetric about, or
  `nothing`; the `digits` its values are written with as text, as `value_digits` gives
  them; where it has it, `prefixed`, whether a value written takes the SI prefix that reads
  best for it, `86 mW`; and, where it has them, its `excursion` levels over a limit: the
  `gate` inside the limit that re-arms a count of excursions and the `band` a rise is
  measured from, distances in the engine's unit, or fractions of the limit where
  `relative` is set.
- `other_quantity`, the look of a quantity the style does not name, and of plain numbers.
- `value_digits`, the digits a value is written with as text, at each precision: `short`,
  beside a mark; `nominal`; `long`, on hovering a mark. Each is `(; sigdigits=n)`, `n`
  significant digits, or `(; digits=n)`, `n` decimals. These are the digits of plain
  numbers and of a quantity whose look gives none.
- `no_value`, the colour of a *Tile* with no value; `tile_color`, the colour of every *Tile*
  where none is given.
- `group_colors`, the colours groups take in turn: `first`, then the colours of the
  colormap named `then`, in its order.
- `line_width` and `legend_line_width`, the width of a line of data and of its legend
  entry.
- `compared_linestyle` and `compared_alpha`, the mark of a run compared against.
- `reference_linestyle`, the mark of a reference value, such as a steady state.
- `limit_linestyle` and `limit_color`, the mark of a limit.
- `error_color` and `error_linestyle`, the mark of what is wrong, such as a row of a matrix
  of links with no link.
- `band_alpha`, the opacity of a band showing the spread within a group.
- `crowded_group` and `crowded_alpha`: a group of more lines than `crowded_group` draws
  them at `crowded_alpha`, so that they read as one band.
- `markersize`, the size of a measurement's markers, in pixels.
- `name_max_width`, the widest a name written beside a mark may be, in pixels, and
  `glyph_width`, the width of an average glyph as a fraction of the font's size, which
  together say how many characters such a name keeps.
- `label_fontsize` and `hint_color`, the size of a small label and the colour of a hint;
  `title_font`, the font of a section's title.
- `legend_max_entries`, the most entries a legend is shown with by default, and beside the
  axis: a longer legend is shown below it.
- `key_gap`, the gap between an axis's own labels and its key, the colour bar and the
  legend beside or below it, in pixels.
- `columns`, the width, in pixel columns, a long series is downsampled to.
- `stack3d`, the marks of the 3D view of a stack; `tilemap`, those of a map; `rankplot`,
  those of a ranking: each dot's marker, whether it is filled, and a colour of its own
  where it has one, the filled markers a dot of another name takes in turn, the fill of a
  hollow marker, the width of a marker's edge, and how far below its row a compared run's
  dots are drawn; `tornadoplot`, the colour of a tornado's lines and baseline; `laneplot`,
  the height of a bar in its lane and the width of an outlined bar's edge; `sectionplot`,
  the colours a section's bands take in turn, the colour of an *Interface*'s line, and the
  colour and width of a held *Layer*'s; `sweepplot`, the fill, size and edge width of the
  hollow dot marking where a line crosses its limit; `linkplot`, the two greys a matrix's
  rows take in turn, the width of a line and of an error's, the size and edge of a link's
  dot, and the slant of the columns' names; `sankeyplot`, the width of a bar, the share of
  the longest column the gaps of the most crowded take, the colours of a bar and a ribbon
  past the first column, a ribbon's opacity, and the halo of a name; `chipviewer`, those
  of the viewer.
"""
const _STYLE = (;
    # The quantities' digits, a first draft: a temperature in decimals, 85 °C, 85.0 °C and
    # 85.04 °C; a difference and a margin, and every quantity that takes a prefix, in
    # significant digits after the prefix, 12 K, 0.14 K, 86 mW, 2.5 W.
    quantities=(;
        # 0 to 120 °C, written in kelvin, the engine's unit, so that a temperature shown in
        # any unit spans the same temperatures.
        temperature=(;
            range=(0.0, 120.0) .+ 273.15,
            colormap=:turbo,
            centre=nothing,
            digits=(; short=(; digits=0), nominal=(; digits=1), long=(; digits=2)),
            # Over a limit: a 3 K gate re-arms the count, above a solver's ripple; the rise
            # is measured from 10 K inside the limit.
            excursion=(; gate=3.0, band=10.0, relative=false),
        ),
        # A power's gate and band are fractions of the limit: a fixed number of watts means
        # nothing across blocks a hundredfold apart.
        power=(;
            range=nothing,
            colormap=:viridis,
            centre=nothing,
            digits=(; short=(; sigdigits=2), nominal=(; sigdigits=3), long=(; sigdigits=4)),
            prefixed=true,
            excursion=(; gate=0.02, band=0.10, relative=true),
        ),
        power_density=(;
            range=nothing,
            colormap=:plasma,
            centre=nothing,
            digits=(; short=(; sigdigits=2), nominal=(; sigdigits=3), long=(; sigdigits=4)),
            prefixed=true,
        ),
        heat_flux=(;
            range=nothing,
            colormap=:cividis,
            centre=nothing,
            digits=(; short=(; sigdigits=2), nominal=(; sigdigits=3), long=(; sigdigits=4)),
            prefixed=true,
        ),
        temperature_difference=(;
            range=nothing,
            colormap=:balance,
            centre=0.0,
            digits=(; short=(; sigdigits=2), nominal=(; sigdigits=3), long=(; sigdigits=4)),
        ),
        # Red at the low end, where a margin is negative: over the limit.
        margin=(;
            range=nothing,
            colormap=:RdBu,
            centre=0.0,
            digits=(; short=(; sigdigits=2), nominal=(; sigdigits=3), long=(; sigdigits=4)),
        ),
        energy=(;
            range=nothing,
            colormap=:viridis,
            centre=nothing,
            digits=(; short=(; sigdigits=2), nominal=(; sigdigits=3), long=(; sigdigits=4)),
            prefixed=true,
        ),
        length=(;
            range=nothing,
            colormap=:viridis,
            centre=nothing,
            digits=(; short=(; sigdigits=2), nominal=(; sigdigits=3), long=(; sigdigits=4)),
            prefixed=true,
        ),
    ),
    other_quantity=(; range=nothing, colormap=:viridis, centre=nothing),
    # Plain numbers, and a quantity the style does not name: three significant digits beside
    # a mark, four on hovering it.
    value_digits=(; short=(; sigdigits=3), nominal=(; sigdigits=3), long=(; sigdigits=4)),
    no_value=:gray75,
    tile_color=:gray75,
    # Wong's colours, which readers who do not see every colour still tell apart, then
    # Glasbey's, chosen to be as distinct from each other as colours can be.
    group_colors=(;
        first=("#0072B2", "#E69F00", "#009E73", "#CC79A7", "#56B4E9", "#D55E00", "#F0E442"),
        then=:glasbey_bw_n256,
    ),
    line_width=1.5,
    legend_line_width=2.0,
    compared_linestyle=:dash,
    compared_alpha=0.5,
    reference_linestyle=:dot,
    limit_linestyle=:dot,
    limit_color=:black,
    # A crimson, apart from the group colours' vermillion, and dashed, so that a mark of
    # an error cannot pass for a group's.
    error_color="#C8102E",
    error_linestyle=:dash,
    band_alpha=0.2,
    crowded_group=10,
    crowded_alpha=0.4,
    markersize=6,
    # A name written beside a mark is cut past this width, in pixels, reckoned at an
    # average glyph of 0.6 of the font's size, so that long names do not run over the
    # figure.
    name_max_width=120,
    glyph_width=0.6,
    label_fontsize=12,
    hint_color=:gray40,
    title_font=:bold,
    legend_max_entries=10,
    key_gap=8,
    columns=2000,
    stack3d=(;
        edge_color=:gray80,
        edge_width=0.5,
        group_width=2.5,
        group_halo_color=(:black, 0.7),
        selection_color=:red,
        selection_width=4.0,
        coupling_color=(:gray50, 0.3),
        coupling_width=0.5,
        coupling_highlight_color=(:gray15, 0.9),
        coupling_highlight_width=1.5,
    ),
    tilemap=(;
        leaf_edge_color=(:black, 0.25),
        leaf_edge_width=0.5,
        node_edge_color=:black,
        node_edge_width=1.5,
        name_halo_color=:white,
        name_halo_width=2.0,
    ),
    rankplot=(;
        dots=(;
            peak=(; marker=:circle, filled=true),
            average=(; marker=:circle, filled=false),
            last=(; marker=:diamond, filled=true),
            # A setting low and high, told apart by colour: Wong's blue and vermillion.
            low=(; marker=:circle, filled=true, color="#0072B2"),
            high=(; marker=:circle, filled=true, color="#D55E00"),
        ),
        other_dots=(:circle, :rect, :utriangle, :dtriangle, :star5),
        hollow_fill=:white,
        dot_strokewidth=1.5,
        limit_strokewidth=1.2,
        markersize=9,
        limit_markersize=7,
        limit_height=0.3,
        compared_dodge=0.2,
    ),
    # Neutral, so that the colours of a setting low and high stand out against the line.
    tornadoplot=(; color=:gray45),
    laneplot=(; bar_height=0.6, outline_width=1.5),
    # Two light greys, so that a profile's line reads against the bands; the Interfaces in
    # orange and the held Layers in blue, apart from both.
    sectionplot=(;
        band_colors=((:gray, 0.10), (:gray, 0.18)),
        interface_color=:darkorange3,
        held_color=:steelblue,
        held_width=3.0,
    ),
    sweepplot=(; crossing_fill=:white, crossing_markersize=10, crossing_strokewidth=1.5),
    # Bars a sliver of the space between two columns; the gaps of the most crowded column
    # together half the longest column, the same gap in every column, as d3-sankey keeps it.
    sankeyplot=(;
        bar_width=0.06,
        gaps=0.5,
        bar_color=:gray30,
        ribbon_color=:gray45,
        ribbon_alpha=0.4,
        name_halo_color=(:white, 0.9),
        name_halo_width=3.0,
    ),
    # Two greys apart enough that a row is followed across the columns' lines.
    linkplot=(;
        row_colors=(:gray35, :gray70),
        line_width=1.0,
        error_width=1.5,
        markersize=10,
        dot_stroke_color=:white,
        dot_strokewidth=1.0,
        column_name_rotation=π / 4,
    ),
    chipviewer=(; floor_color=(:gray60, 0.5), floor_width=0.5),
)

"""
    _look(quantity) -> NamedTuple

Return how `quantity` looks, its `range`, `colormap` and `centre`, and its `digits` and
`prefixed` where it has them, from the style: a [`Quantity`](@ref) the style names by its
name, any other quantity and `nothing` as the style's other quantity.
"""
_look(quantity::Quantity) = get(_STYLE.quantities, quantity.name, _STYLE.other_quantity)
_look(::Nothing) = _STYLE.other_quantity

"""
    _fitted_name(name::AbstractString, fontsize::Real) -> String

Return `name` as written beside a mark at `fontsize`: whole where it fits the style's
`name_max_width`, reckoned at `glyph_width` of the size per character, and otherwise cut,
its last kept character replaced by `…`. At least one character is kept before the `…`.
"""
function _fitted_name(name::AbstractString, fontsize::Real)
    keep = max(2, floor(Int, _STYLE.name_max_width / (_STYLE.glyph_width * fontsize)))
    length(name) <= keep && return String(name)
    return first(name, keep - 1) * "…"
end
