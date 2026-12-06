# CLAUDE.md

## What this is

KRRF (Kinodynamic Rapidly-Exploring Random Forest), RA-L 2024 (DOI 10.1109/LRA.2024.3478570):
multi-goal kinodynamic motion planning in 2D polygonal maps. A forest of kinodynamic
RRT-like trees (one per target) is grown with Monte-Carlo propagation until trees
connect; the pairwise connection costs form a TSP instance solved with LKH; the tour
is then re-planned segment by segment ("guiding") along the forest paths to give a
single feasible kinodynamic trajectory through all targets.

## Build (native)

Deps (Ubuntu 22.04): `build-essential libsdl1.2-dev libsdl-gfx1.2-dev libsdl-image1.2-dev
libgsl-dev libcairo2-dev libflann-dev liblz4-dev`. RAPID 2.01 (UNC collision library)
is NOT in the repo: put its sources in `src/libs/rapid/` with `.C` renamed to `.cc`.

```
cd src
make CXX=g++            # test_krrf (Makefile defaults to ccache g++)
mkdir -p libs/LKH/LKH-2.0.10/SRC/OBJ && make lkh   # ./LKH TSP solver (called via system("./LKH ..."))
```

## Run

From `src/` (binary calls `./LKH` from the cwd):
```
./test_krrf 1 -srand 100001 -map maps/potholes.fig.tri -target targets/potholes.fig_5.txt \
  -problem 0 -iters 1 -dtg 50 -mxtime 1.5 -mcp 10 -exprob 0.7 -regexpl 100 -size 5000 \
  -robot :I10x50 -amax 10 -draw 1 -pt 2 -o out
```
Outputs: `out.stat` (Final_path_length, Final_Time, node counts; failure = length 1e7,
time 1000), `out.nodes` (final trajectory states), `out_out.txt` (LKH tour),
`out.0000NN.pdf` (drawings with `-draw 1 -pt 2`), `out.pid-*.log`.
`-amax` = total guided-segment attempts and must be >= number of targets
(`testing_KRRF.sh` omits it -> default 1 -> always fails; `run_krrf.sh` uses 10).

## Architecture

- `test_krrf.cc` — driver (`test_KRRF_basic`): loads map/targets, builds KRRF, writes LKH
  `.tsp/.par`, runs LKH, calls `generate_TSP_guiding`, writes stats/outputs. Robot model
  chosen by `typedef ... TGlobalRobot` (CRobotCarLike default; CRobotDiff, CRobotBike).
- `krrf.h` — the KRRF planner (forest growth, shortest_trajs, TSP guiding).
- `CRobot*.cc` — robot kinematic models; `mapr.cc`, `RAPID` — map/collision checking.
- `libs/` — gui (Cairo/SDL painters), mpnn2 (NN), triangle, LKH-2.0.10, rapid (empty upstream).
- `maps/*.tri`, `targets/*.txt` — benchmark maps and target sets (5..100 targets).
- `plot_tour.py`, `testing_KRRF*.sh` — plotting and benchmark scripts.

## Docker (replication)

```
docker build --progress=plain -t osrr/ctu-mrs__krrf:demo .
docker run --rm --name osrr_krrf -v $PWD/out:/out osrr/ctu-mrs__krrf:demo
docker run --rm --name osrr_krrf osrr/ctu-mrs__krrf:demo maps/bugtrap1.tri targets/bugtrap_50.txt
```
`docker/run_demo.sh` (entrypoint) runs 5 maps x {5,20} targets x 3 seeds with the paper's
parameters and prints `[demo] RESULT: PASS|FAIL`; final-route PDF/PNG in `/out`.
RAPID 2.01 is fetched from a pinned public GitHub mirror at build time. CPU only.
