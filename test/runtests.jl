# Copyright (c) 2026 gv.bambini@gmail.com
# SPDX-License-Identifier: Apache-2.0

using CalvanaPlots
using ParallelTestRunner

# Every `test_*.jl` under this directory runs, discovered rather than listed: a listing is a
# second place to edit when a file is added, and forgetting it fails silently, since the new
# file simply never runs. The other `.jl` files here, `setup.jl` among them, are not tests.
testsuite = find_tests(@__DIR__)
filter!(((name, _),) -> startswith(basename(name), "test_"), testsuite)

# Each test file runs in a module of its own, on one of several worker processes. `setup.jl`
# is loaded into every file's module before the file runs.
const SETUP = joinpath(@__DIR__, "setup.jl")

runtests(CalvanaPlots, ARGS; testsuite, init_code=:(include($SETUP)))
