# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

# The common style: the numbers that shape every figure and depend on where it is shown, a
# screen or a page, kept in one place.

"""
    _STYLE

The numbers every figure takes its look from:

- `legend_max_entries`, the most entries a legend is shown with by default;
- `columns`, the width, in pixel columns, a long series is downsampled to;
- `crowded_group`, the number of lines above which a group's lines are drawn faint, so that
  they read as one band;
- `crowded_alpha`, the opacity of those lines.
"""
const _STYLE = (; legend_max_entries=10, columns=2000, crowded_group=10, crowded_alpha=0.4)
