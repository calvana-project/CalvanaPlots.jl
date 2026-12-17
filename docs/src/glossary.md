# Glossary

CalvanaPlots draws what CalvanaEngine defines, and uses the engine's words with the engine's
meaning. Where these pages and the docstrings write a word as a term, such as *Tile*, it means
what the engine's glossary says; each term below links to its entry there.

| Term | In the engine's glossary |
|---|---|
| *Activity* | [power](https://calvana-project.github.io/CalvanaEngine.jl/dev/description/overview/#glossary-power) |
| *Boundary Tile* | [compile](https://calvana-project.github.io/CalvanaEngine.jl/dev/description/overview/#glossary-compile) |
| *Datum* | [the stack](https://calvana-project.github.io/CalvanaEngine.jl/dev/description/overview/#glossary-stack) |
| *Elevation* | [the stack](https://calvana-project.github.io/CalvanaEngine.jl/dev/description/overview/#glossary-stack) |
| *Interface* | [the stack](https://calvana-project.github.io/CalvanaEngine.jl/dev/description/overview/#glossary-stack) |
| *Layer* | [the stack](https://calvana-project.github.io/CalvanaEngine.jl/dev/description/overview/#glossary-stack) |
| *Leaf* | [the tree](https://calvana-project.github.io/CalvanaEngine.jl/dev/description/overview/#glossary-tree) |
| *Material* | [the stack](https://calvana-project.github.io/CalvanaEngine.jl/dev/description/overview/#glossary-stack) |
| *Node* | [the tree](https://calvana-project.github.io/CalvanaEngine.jl/dev/description/overview/#glossary-tree) |
| *Region* | [the plane](https://calvana-project.github.io/CalvanaEngine.jl/dev/description/overview/#glossary-plane) |
| *Root* | [the tree](https://calvana-project.github.io/CalvanaEngine.jl/dev/description/overview/#glossary-tree) |
| *Run* | [simulation](https://calvana-project.github.io/CalvanaEngine.jl/dev/description/overview/#glossary-simulation) |
| *Step* | [simulation](https://calvana-project.github.io/CalvanaEngine.jl/dev/description/overview/#glossary-simulation) |
| *Tile* | [compile](https://calvana-project.github.io/CalvanaEngine.jl/dev/description/overview/#glossary-compile) |

## Words of this package

These words have a meaning of their own in CalvanaPlots, used as keyword names and in the
docstrings; they are written plainly.

| Word | Means |
|---|---|
| group | a set of *Tiles*, or of series, a figure draws and names together, one number per *Tile* or per series in `groups`: the *Tiles* of a selection of the tree, or of a domain. A 3D view outlines a group and moves it as one in a radial explode; a figure over time draws a group's lines in one colour, with one legend entry |
| series | one row of values over time, drawn as one line: a *Tile*'s temperature over a *Run*, or a row of numbers given |
| selection | the *Tiles* a 3D view outlines in its highlight colour, in `selection`: what a click picked |
| inset | the length every *Tile* of a 3D view is shrunk by on each side, so that neighbours stand apart |
| explode | the gap a 3D view opens between each *Layer* and the one it rests on; a radial explode moves groups apart in the plane instead |
| coupling line | a line a 3D view draws between two *Tiles* the engine couples vertically, from the centre of the area they share |
| quantity | what a figure's values are and how they are shown, a `Quantity`: its name, its label, the unit it is shown in, whether its values add up and which way is worse; `TEMPERATURE` is shown in °C. The unit the engine gives each quantity in, kelvin for a temperature, and how a value in it converts, are kept apart from it, in one place. How a quantity looks, its colour range and colormap and the digits its values are written with, is the style's |
| units | the system of units a figure works in, in and out, its `units`: `:plot`, each quantity in its unit, °C, W, W/mm², J, s, or `:engine`, each in the engine's, K, W, W/m², J, s. Every number a caller gives a figure, and every number it shows or keeps, is in that system; a figure reading a run converts the engine's values into it. Left out by a figure drawn into an axis that holds plots, it is theirs |
| precision | how many digits a value is written with as text: short, beside a mark on a figure; nominal; long, on hovering a mark. The digits of each are the style's |
| linked colours | plots whose colour ranges `linkcolors!` joins, a link group: each spans the values of them all, so that one colour is one value in every plot; linking a plot of one group with a plot of another joins the two groups |
| link group | the plots a map, a 3D view or lanes are linked with, itself included, kept on the plot from when it is made, at first the plot alone: `linkcolors!` joins the groups of the plots it is given into one, whose plots take one colour range; a plot deleted from its figure no longer counts in its group, and a plot that colours by categories or in one colour is never linked into one |
| ranking | rows of groups, one each, their dots on one axis, ordered by a margin, a dot or as given |
| reduction | how a group's values at one time become one value on its line: the sum of an additive quantity such as power, the worst *Tile* of a quantity with a way that is worse, the mean of any other and of plain numbers, or a function given |
| lead | how far the worst group stands from the median of all the groups at a time, the worst one included; never negative; the group that leads is the worst |
| key | what stands beside a figure's axis, or its 3D scene, to read its marks: a legend, which names what each colour or line is, a colour bar, which gives what each colour is worth, or both; to the right of the axis, and a legend of many entries below it |
| dot | one of a ranking's values on a row: from a run, a moment of a group's line, such as its `:peak` or `:average`; from plain numbers, a column the caller names |
| margin | the room a group's dot leaves to its limit, below it, or above it for a quantity worse lower; a row's margin is its tightest dot's |
| tornado | a ranking of settings: each row one setting, its dots the answer with it moved low and high, the widest gap on top, and a baseline, the answer with no setting moved |
| reference | a value a ranking draws as one dotted line across its rows, such as a tornado's baseline |
| lane | one row of a chart over time, holding a bar for each interval of one core, group or other thing, coloured by what the interval is |
| interval | a stretch of time with a start, a stop and a category, one bar in a lane |
| excursion | a stretch over a limit, from the line's crossing of it until it is back a gate inside it, 3 K for a temperature: a line wobbling at its limit makes one excursion, not one per wobble |
| sweep | several runs that differ in one setting, each giving an answer per group, drawn against the setting |
| crossing | where a group's line in a sweep meets its limit: a setting estimated by a straight line between the two runs on either side |
| front | in a trade-off of a gain against a cost, the runs no other run beats: none is at least as good on both and better on one |
| link | a source joined to a target, such as an *Activity* to a *Leaf* that runs it; a matrix of links draws each as a dot where the source's column meets the target's row |
| ribbon | in a Sankey diagram, one link drawn as a band as wide as its weight, from the bar of where it comes from to the bar of where it goes |
| section | a chip's stack seen from the side: each *Layer* a band, each *Interface* a line on the face between two, a *Layer* held at a fixed temperature a line beyond the end it meets |
| column (of a section) | a region seen from above, such as a block's, projected through every *Layer* of a section; its value on a *Layer* is the mean of the *Tiles* it crosses, each weighted by the area it shares with them |
| profile | a column's values drawn across a section, a dot on each *Layer*'s band, the dots joined in order of height |
| gate | how far inside its limit a line has to return before its next crossing counts as a new excursion |
| rise | how fast a line reached its limit: the time from last standing a band inside the limit, 10 K for a temperature, to crossing it |
| moment | the point of a run a figure reads its values at, in the same words in every figure: each element's `:peak`, its largest value over the run's *Steps*, its `:trough`, its smallest, its `:average` or its `:last`; every element at the `:total_peak`, the *Step* at which their total is largest, for a quantity that adds up; or a *Step* by number. A map or a section of a run says which, or gives a `time`, the *Step* ending nearest to it |
| style | the look of every figure, kept in one place: each quantity's colour range and colormap, the colours groups take in turn, the marks of a compared run, a reference value and a limit, line widths and sizes; `calvana_theme` gives it to plots made with Makie's own functions |
