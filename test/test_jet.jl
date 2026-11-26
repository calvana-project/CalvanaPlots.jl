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
    # The second pass leaves out what fails inside Makie and its layout package,
    # GridLayoutBase: analysed at the types a call into them declares, their layout and
    # scene code reports field errors no value reaches, such as a `GridLayoutBase.Mixed`
    # asked for its `padding`. A typo of this package's own still fails in Base, outside
    # both, and is still reported.
    JET.test_package(
        CalvanaPlots;
        mode=:typo,
        ignored_modules=(
            JET.AnyFrameModule(Makie), JET.AnyFrameModule(Makie.GridLayoutBase)
        ),
    )
end
