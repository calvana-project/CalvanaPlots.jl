# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

@testset "group numbers per series become each group's series" begin
    @test CalvanaPlots._series_members([2, 1, 2], 3) == [[2], [1, 3]]
    @test CalvanaPlots._series_members(nothing, 2) == [[1], [2]]
end
