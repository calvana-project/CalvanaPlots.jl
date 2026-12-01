# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using JET
using Makie: Makie

@testset "Code linting (JET.jl)" begin
    # Two passes, each blind to what the other sees. The first reports problems raised in
    # the package's own lines, such as a call with no matching method; the second, an
    # undefined name or a misspelt field, which fails inside Base and the first filters
    # out. Unfiltered, JET also analyses every method at its declared argument types and
    # reports errors deep inside Base on paths no value can take, which change with each
    # new dependency and Julia release.
    JET.test_package(CalvanaPlots; target_modules=(CalvanaPlots,))
    # The second pass leaves out what fails inside Makie: analysed at the types a call into
    # it declares, Makie's layout and scene code reports field errors no value reaches. A
    # typo of this package's own still fails in Base, outside Makie, and is still reported.
    # It also leaves out what passes through one function of GridLayoutBase, Makie's layout
    # library, called directly to insert a legend's column: `determinedirsize` checks that a
    # layout's `alignmode[]` is `Outside`, then reads it again for its `padding`, and JET,
    # which does not narrow the second read, reports a `GridLayoutBase.Mixed` with no
    # `padding`. The rest of GridLayoutBase is still analysed.
    JET.test_package(
        CalvanaPlots;
        mode=:typo,
        ignored_modules=(
            JET.AnyFrameModule(Makie),
            JET.AnyFrameMethod(Makie.GridLayoutBase.determinedirsize),
        ),
    )
end
