```@meta
CurrentModule = CalvanaPlots
```

# CalvanaPlots

Plots of what [CalvanaEngine](https://github.com/calvana-project/CalvanaEngine.jl) describes
and runs, drawn with [Makie](https://docs.makie.org). Load a Makie backend to display them:
GLMakie for a window, WGLMakie for the browser, CairoMakie for files.

## The 3D view of a chip's stack

[`stackplot3d`](@ref) draws each [*Layer*](@ref "Glossary") of a compiled chip as the boxes of
its [*Tiles*](@ref "Glossary"), in a
scene to rotate and zoom. What it draws is computed apart from Makie, by
[`stack_geometry`](@ref). Coloured by a value per *Tile*, it shows a colour bar beside the
scene, and coloured by a category per *Tile*, a legend, as every figure places its key:

```julia
using CalvanaEngine, CalvanaPlots, GLMakie

(; chip, catalog) = compile_chip(load_config("chip.yaml"), load_floorplan("floorplan.yaml"))
stackplot3d(chip, catalog)
stackplot3d(chip, catalog; color=T, quantity=CalvanaPlots.TEMPERATURE)  # with a colour bar
```

## The viewer

[`chipviewer`](@ref) opens the same view with its controls: a metric menu and colour bar,
sliders to explode, thicken, shrink and spread the *Tiles*, a toggle per *Layer*, groupings by
path or by domain, and hover and click selection. Display it in a GLMakie window:

```julia
(; figure) = chipviewer(chip, catalog; metrics=(temperature=T, power=P))  # T in °C
display(figure)
```

Temperatures in K, as the engine gives them, take `units=:engine`, as every figure's
numbers do. `examples/chipviewer.jl` opens the viewer so, on an accelerator of realistic
dimensions.

## Values over time

[`timeplot`](@ref) draws a run's temperatures over time, in one call, with the axes
labelled, the [*Tiles*](@ref "Glossary") grouped as they were asked for, and a legend naming
the groups:

```julia
using CalvanaEngine, CalvanaPlots, GLMakie

timeplot(run, 5)                         # Tile 5 of a ChipRun, in °C over the run
timeplot(run, [3, 5, 8])                 # three Tiles, three groups
timeplot(run, ["/GPU/SM0", "/GPU/SM1"])  # every Tile of each, one colour a Node
```

From plain numbers, `timeplot(times, values)` takes the times in s and a vector, or a matrix
with one series a row; `groups` and `names` group and name them, and `quantity` labels them.
A long run is downsampled before it is drawn, keeping every peak.

## A group's line over time

[`groupplot`](@ref) draws each group of *Tiles* over a run as one line: its hottest *Tile*
for a temperature, with a band from its coolest to its hottest behind it; its total for a
power. With no selection, the groups are the *Nodes* that part the chip. `reduction` takes
any function of a group's values instead, such as `minimum` or `Statistics.mean`:

```julia
groupplot(run)                                          # GPU, CPU, NPU, each its hottest Tile
groupplot(run, ["/GPU", "/CPU"]; quantity=CalvanaPlots.POWER)  # each one's total power
```

## How far the worst group stands out

[`leadplot`](@ref) draws, over a run, how far the worst group stands from the others: its
distance from the median of all the groups, in the colour of the group that leads, so a lead
that changes hands shows. With no selection, the groups are the *Nodes* that part the chip:

```julia
leadplot(run)                                     # the hottest group's lead, in K
leadplot(run, ["/GPU", "/CPU", "/NPU"]; quantity=CalvanaPlots.POWER)  # the largest power's
```

## The map of a Layer

[`tilemap`](@ref) draws one [*Layer*](@ref "Glossary") seen from above, each
[*Tile*](@ref "Glossary") at its region, coloured by a value with a colour bar, or by a
category, such as its voltage domain, with a legend. Every *Leaf* is outlined thinly, and
the *Nodes* of the first level that parts the *Layer* are outlined and named. From a run,
the moment is always said: each *Tile*'s `:peak`, `:trough` or `:average` over the run's
*Steps*, the `:last` *Step*, the `:total_peak` of a power, a *Step*'s number, or a `time`
in s, the *Step* ending nearest to it:

```julia
tilemap(run, chip, :DIE; moment=:peak)                         # temperature, in °C
tilemap(run, chip, :DIE; moment=:average, quantity=CalvanaPlots.POWER_DENSITY)
tilemap(run, chip, :DIE; time=1.0)                             # the Step ending nearest 1 s
tilemap(chip, catalog, :DIE; color=domains)                    # a category per Tile
```

## A ranking of groups

[`rankplot`](@ref) draws one row per group, its values as dots on one axis, joined: from a
run, each group's average and peak over the run, its hottest *Tile*'s. Given limits, each
is marked on its row, and the rows are ranked by the room left to them, the least first:

```julia
rankplot(run; limits=Dict("/GPU" => (peak=95, average=85), "/HBM*" => (peak=85,)))
```

A second call into the same axis draws another run's dots on the same rows, translucent, to
compare the two.

## What an answer depends on most

[`tornadoplot`](@ref) draws how far one answer moves as each setting is moved: one row per
setting, the answer with the setting low and with it high, joined, the widest gap on top, and
the answer with no setting moved as a dotted line across the rows. The answers are the
caller's, read from the runs of each setting:

```julia
tornadoplot(
    ["sink transfer", "paste thickness", "ambient"],
    [95.0, 84.0, 85.0],                 # the GPU's peak, each setting low, in °C
    [79.0, 89.0, 87.0];                 # and high
    baseline=86.0,
    quantity=CalvanaPlots.TEMPERATURE,
)
```

## Lanes over time

[`laneplot`](@ref) draws lanes across a time axis, one row each, a bar for each interval
from its start to its stop, coloured by what it is: what ran on each core, which block led,
when each block was over its limit. It takes intervals as the columns of a table, one per
index; a state at every *Step*, cut where it changes; or a run:

```julia
laneplot(h.core, h.start, h.stop, h.task)            # columns of a table, times in seconds
laneplot(run, :leader)                               # which group is hottest, when
laneplot(run; limits=Dict("/GPU" => (peak=95,)))     # each excursion over a limit
```

Over its limits, each group's temperature is drawn behind its lane, so that a near miss
shows, and each excursion is one bar: it lasts from the crossing until the line is back a
gate inside the limit, 3 K for a temperature, so a line wobbling at its limit is one
excursion, not one per wobble, the way a cycle count or a thermal trip with hysteresis
counts it. `plot.totals[]` holds, for each block, how many excursions, the time over the
limit and the fastest rise to it. A lane that changes more often than the screen can show
is drawn as it can be shown, a crossing of a limit never lost.

## The stack from the side

[`sectionplot`](@ref) draws a chip's stack from the side: each [*Layer*](@ref "Glossary") a
band, named with its thickness, each *Interface* a dashed line on the face it lies on, and
the ambient air a line beyond the end of the stack, with its temperature. The bands are
equally high unless `heights=:thickness` asks for each as thick as it is. From a run, a
profile goes up each column asked for, at a moment, a dot on each band, with the rise
between two dots written beside the first profile:

```julia
sectionplot(chip, catalog)                                             # the stack alone
sectionplot(run, chip; columns=["/GPU/SM0", :hottest, :average], moment=:last)
```

A column is the region of a block, or of the hottest *Tile*, projected through every
*Layer*; its value on a *Layer* is the mean of the *Tiles* it crosses, weighted by the area
each shares with it, so the column keeps its width however a *Layer* above is cut, and a
finer cut changes its value only by the finer detail it shows. The dots are the
temperatures the model holds, one at the middle of each *Layer*; the line between two is
only a join.

## An answer against a setting

[`sweepplot`](@ref) draws a sweep: several runs that differ in one setting, each giving an
answer per group, the setting across and the answer up, a line per group through its runs.
Given limits, as [`rankplot`](@ref) takes them, each is a dotted line, and where a group's
line crosses its limit, the crossing is marked and its setting written at the bottom of the
axis: the setting a block needs to stay under its limit. The answers are the caller's, read
from each run:

```julia
sweepplot(
    [0.5, 1.0, 2.0, 4.0],                         # a sink's heat transfer, W/K
    [118.0 101.0; 104.0 92.0; 91.0 83.5; 81.5 76.5];   # each block's peak, in °C
    names=["/GPU", "/CPU"],
    quantity=CalvanaPlots.TEMPERATURE,
    label="Sink heat transfer (W/K)",
    limits=Dict("*" => (peak=95,)),
)
```

A crossing lies between two runs; its setting is estimated by a straight line between them,
so more runs near it give a closer estimate.

## A trade-off between a gain and a cost

[`paretoplot`](@ref) draws what several runs gain against what they cost, a point per run:
its speed across, say, and its peak temperature up. A run is beaten where another is at least
as good on both and better on one; the runs none beats are the front, marked, named and
joined, the best trade-offs, and choosing among them is giving some of one for more of the
other. Which way is better on each axis comes from its quantity, a temperature better lower;
a run past the `limit` on the cost is faded and left off the front:

```julia
paretoplot(
    [1.00, 1.10, 1.22, 1.05, 1.15, 1.30],      # each run's speed, relative
    [78.0, 83.0, 91.0, 85.0, 80.0, 99.0];      # and its peak, in °C
    names=["A1", "A2", "A3", "B1", "C2", "B3"],
    cost_quantity=CalvanaPlots.TEMPERATURE,
    gain_label="Speed (relative)",
    limit=95,
)
```

The front is joined by straight lines, or with `front=:steps` by a staircase, which claims
nothing between two runs: from one to the next it rises at the slower run's speed to the
hotter run's temperature before going across.

## Which inputs feed which blocks

[`linkplot`](@ref) draws a matrix of links: a column per source, a row per target, and a
dot where a link joins them. From a compiled chip, before any run, the sources are the
*Activities* its vocabulary declares and the targets its *Leaves*: a link in the wrong place
is a dot in the wrong place, and a link forgotten is a row or a column with no dot, drawn as
a dashed red line, left in its place and named in red with `(no link)`. Mistakes like these
compile, since each declaration is valid on its own; the matrix is where they show:

```julia
linkplot(chip, catalog)                          # every Activity against every Leaf
linkplot(chip, catalog, ["/GPU", "/CPU", "/HBM"])  # a row per group
linkplot(["COMPUTE", "MEMORY"], ["/CORE", "/L2"])  # plain names, one per link
```

## How a total divides and where it goes

[`sankeyplot`](@ref) draws a Sankey diagram: each name a bar as long as what flows through
it, each link a ribbon as wide as its weight, so that the first column reads how a total
divides and the columns after it where it goes. The quantity must add up, such as power,
energy or time; the columns follow the links, each name one column right of what flows into
it, and a link that crosses a column goes through a gap kept for it there:

```julia
sankeyplot(
    ["VDD", "VDD", "/CORE", "/CORE", "/L2"],     # where each flow comes from
    ["/CORE", "/L2", "sink", "board", "sink"],   # where it goes
    [3.0, 1.0, 2.5, 0.5, 1.0];                   # how much, in W
    quantity=CalvanaPlots.POWER,
)
```

A bar whose in-flow and out-flow differ is drawn as two half-bars, each as long as its side,
and named with both. The bars of a column keep the order their names first appear in;
`order=:fewer_crossings` moves them so that fewer ribbons cross.

## One system of units

A figure works in one system of units, in and out. With `units=:plot`, the default, a
temperature is in °C, a power in W, a power density in W/mm², an energy in J and a time in
s; with `units=:engine`, in the engine's own units, K, W, W/m², J and s. Every number given
to a figure, its values, limits, ranges and distances, is in that system, and so is every
number it shows and keeps on its plot; a figure reading a run converts the engine's values
into it:

```julia
tilemap(stack, :DIE; color=[45.0, 85.0], quantity=TEMPERATURE)          # in °C
tilemap(stack, :DIE; color=[318.15, 358.15], quantity=TEMPERATURE, units=:engine)
rankplot(run; limits=Dict("/GPU" => (peak=95,)))                         # 95 °C
```

A figure drawn into an axis that holds plots already, by its `!` form, takes their units
where `units` is left out, and converts a run's values into them; naming other units for a
series draws it on a second value axis.

A value written on a figure, beside a mark or on hovering it, takes the SI prefix that reads
best for it where its quantity takes one, then the digits its quantity is written with: a
temperature in decimals, `85 °C`, a difference in significant digits, `0.14 K`, a power
after its prefix, `86 mW`.

Maps, 3D views and lanes compared by colour take one colour range with
[`linkcolors!`](@ref), as Makie's `linkaxes!` gives axes one span. Linking is transitive:
maps `a` and `b` linked, then `b` and `c`, take one range, the three of them.

## One look for every figure

Every figure takes its look from the package's style: each quantity's colour range and
colormap ([`TEMPERATURE`](@ref) spans 0 to 120 °C, whatever the values, so that two
figures of it compare), the colours groups take in turn, line widths and sizes. A figure
given a [`Quantity`](@ref) finds its look there. [`calvana_theme`](@ref) gives the same
look to plots made with Makie's own functions, such as a bar chart beside a CalvanaPlots
figure:

```julia
using CalvanaPlots: calvana_theme
using CairoMakie

with_theme(calvana_theme()) do
    barplot(1:3, [4.0, 2.0, 3.0])
end
```

The API is listed under [CalvanaPlots](@ref "CalvanaPlots API"), and the internals on a page
for each part of the package: [data](@ref "Data"), the numbers a figure needs; the figures,
what each draws and its recipe, on a page per subject, from [what they
share](@ref "Figures: shared") to [the rankings](@ref "Figures: rankings"); and
[apps](@ref "Apps"), the viewer.
