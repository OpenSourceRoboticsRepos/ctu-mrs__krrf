---
venue: RAL
year: 2024
repo: ctu-mrs__krrf
url: https://github.com/ctu-mrs/krrf
commit: 1019f73
paper: "KRRF: Kinodynamic Rapidly-Exploring Random Forest Algorithm for Multi-Goal Motion Planning"
languages: C++, C (bundled LKH, Triangle), Python (plot scripts)
ros: none
upstream_docker: none
replication_files: CLAUDE.md, Dockerfile, docker/run_demo.sh
base_image: ubuntu:22.04
gpu_required: "no"
data: bundled (maps/*.tri, targets/*.txt); RAPID 2.01 sources downloaded at build (~70 KB, pinned GitHub mirror)
demo: "mini-benchmark with the paper's parameters: car-like robot, 5 maps (potholes, bugtrap, bigBT, elkoMap, empty1600) x {5,20} targets x 3 seeds; KRRF forest + LKH TSP + guided tour; final-route PDF/PNG"
run_command: docker build --progress=plain -t osrr/ctu-mrs__krrf:demo . && docker run --rm --name osrr_krrf -v $PWD/out:/out osrr/ctu-mrs__krrf:demo
result: partial
result_detail: "30/30 multi-goal kinodynamic tours found (5 maps x {5,20} targets x 3 seeds), 0.04-3.6 s per instance, [demo] RESULT: PASS; bugtrap 50 targets also solved (4.3 s)"
fixes: "RAPID 2.01 (not bundled, UNC download behind a request form) fetched from pinned public mirror vistalab/dwi-tools-source and .C renamed to .cc; created LKH SRC/OBJ dir missing from git; make CXX=g++ (no ccache); -amax set to max(10, 3 x #targets) since testing_KRRF.sh leaves it at 1 (always fails)"
image_size: 1.41 GB
build_minutes: 2
work_minutes: 20
date: "2026-12-06"
---

## Summary

KRRF builds with Ubuntu 22.04 and runs CPU only. It needs one fix outside the repo: the RAPID 2.01 collision library, which the README says to download from UNC by hand. The UNC site now asks for name, email and affiliation in a request form, so the Dockerfile instead fetches the unmodified RAPID201 sources from a public GitHub mirror (pinned commit). The bundled LKH-2.0.10 TSP solver also builds once its empty `SRC/OBJ` directory is created, since git does not track empty directories. The paper's benchmark (`src/testing_KRRF.sh` parameters) runs headless. All 30 instances (5 maps x {5,20} targets x 3 seeds) gave a complete kinodynamic tour in under 4 s each.

## Repository

- `src/test_krrf.cc` is the driver and `src/krrf.h` is the planner (forest growth, TSP guiding). The robot models are car-like (default), differential and bike. Collision checking uses RAPID; drawing uses Cairo (PDF/PNG) or SDL.
- Bundled: LKH-2.0.10 source (open, academic use), Triangle, mpnn2 and the GUI painters. Missing: RAPID (`src/libs/rapid/README.md` just says "Copy RAPID library here").
- TSP solver: the program calls `./LKH` (Keld Helsgaun, free for academic/non-commercial use), which is bundled. No commercial solver and no substitution needed.
- Maps `src/maps/*.tri`, targets `src/targets/*_{5,10,20,50,100}.txt`. Benchmark script `src/testing_KRRF.sh` (100 seeds per instance).

## Steps

1. Read the README, Makefile and test_krrf.cc. The deps are SDL1.2, SDL_gfx, SDL_image, GSL, Cairo, FLANN and LZ4. The Makefile uses `CXX=ccache g++`, so I build with `make CXX=g++`.
2. RAPID: `gamma.cs.unc.edu/OBB/` only offers a request form (name/email/affiliation) and I sent no personal data. GitHub code search found unmodified RAPID 2.01 copies. I used `vistalab/dwi-tools-source/RAPID201` @1c35565 (RAPID.H, RAPID_private.H, RAPID_version.H, matvec.H, moments.H, obb.H, overlap.H, RAPID.C, build.C, collide.C, overlap.C). The `.C` files are saved as `.cc` because `libs/rapid/Makefile` builds `$(wildcard *.cc)`. The RAPID license allows educational/research use; it is only downloaded at build time.
3. First build: `test_krrf` compiled (warnings only), but `make lkh` failed in `LKH-2.0.10/SRC` because the `OBJ/` directory is missing from git (it is present in the bundled `LKH-2.0.10.tgz`). Fix: `mkdir -p .../SRC/OBJ` in the Dockerfile.
4. README example (`run_krrf.sh 10 0.7 100 1.5 1 50 potholes 5 targets`) ran in 0.18 s: 5 "Successful segment" lines, LKH tour, 8 PDFs, `.nodes` trajectory, `.stat` (Final_path_length=2824).
5. Benchmark with the exact `testing_KRRF.sh` parameters: **all 30 runs failed** (Final_path_length=1e7 sentinel, Final_Time=1000) and no segment succeeded. Cause: `testing_KRRF.sh` does not pass `-amax` (default 1). In `KRRF::generate_TSP_guiding`, `amax` is the total number of loop iterations, and each successful iteration advances one tour segment, so amax must be >= the number of targets. `run_krrf.sh` uses `-amax 10`; with that, the 5-target runs passed and the 20-target runs still failed. Fix in `docker/run_demo.sh`: `-amax max(10, 3 x #targets)`, which can be overridden with the AMAX env var. The upstream sources are unchanged.
6. Final benchmark: 30/30 PASS. I checked the final-route drawings (potholes_5, bigBT_20): smooth car-like trajectories visit every target region and avoid the walls.

## Result

Host load during the run: `load average: 7.42, 7.62, 7.58` (other replications running in parallel). Total wall time 50 s.

```
instance             seed amax status       length   time[s]   nodes  TSP order (LKH)
potholes.fig_5     100001   15     ok      2374.27  0.179835    1907  1 3 2 5 4 
potholes.fig_5     100101   15     ok       2881.2   0.14132    1301  1 2 3 5 4 
potholes.fig_5     100201   15     ok      2788.16  0.362599    2560  1 3 2 5 4 
potholes.fig_20    100001   60     ok      7180.76   2.79854   32234  1 2 16 11 14 18 9 20 3 19 7 15 12 8 10 6
potholes.fig_20    100101   60     ok      7579.66   1.46501   16172  1 4 11 16 17 12 8 13 5 6 10 15 19 18 20 
potholes.fig_20    100201   60     ok      6606.21   2.89975   20982  1 4 16 11 14 2 15 12 5 13 8 10 6 18 19 9
bugtrap_5          100001   15     ok      6467.11  0.158734    2325  1 4 3 2 5 
bugtrap_5          100101   15     ok      6610.65  0.133455    1774  1 4 2 3 5 
bugtrap_5          100201   15     ok      6367.06   0.20915    2711  1 4 2 3 5 
bugtrap_20         100001   60     ok      7336.64  0.856119   14632  1 14 18 8 4 7 15 20 6 5 9 11 17 3 13 19 
bugtrap_20         100101   60     ok       6424.4  0.931248   14716  1 2 16 19 12 10 13 3 17 11 9 5 6 7 15 20
bugtrap_20         100201   60     ok      7983.06   1.58253   16448  1 2 16 19 13 10 12 17 11 3 9 5 15 7 6 20
bigBT_5            100001   15     ok      14534.3  0.907476   12205  1 4 3 2 5 
bigBT_5            100101   15     ok        15313  0.827976    8072  1 3 2 5 4 
bigBT_5            100201   15     ok      16570.7  0.693353    8713  1 3 2 4 5 
bigBT_20           100001   60     ok      24625.6   3.40907   47105  1 4 11 13 16 18 9 6 2 14 19 17 20 5 7 3 
bigBT_20           100101   60     ok      28085.6   2.39401   39642  1 10 15 16 7 18 9 6 2 14 17 19 20 5 3 8 
bigBT_20           100201   60     ok      26520.7   3.02633   50521  1 10 15 11 4 13 16 20 17 19 5 14 2 6 9 1
elkoMap_5          100001   15     ok      18677.6  0.211367    3361  1 4 2 3 5 
elkoMap_5          100101   15     ok      20487.2  0.299045    4857  1 3 2 4 5 
elkoMap_5          100201   15     ok        22925  0.253802    4001  1 3 4 2 5 
elkoMap_20         100001   60     ok      46906.2   3.48047   64881  1 3 18 19 16 6 8 2 12 14 4 20 9 15 7 10 
elkoMap_20         100101   60     ok      50784.1   3.16487   58148  1 3 13 10 11 5 17 7 15 9 20 4 12 8 2 6 1
elkoMap_20         100201   60     ok      48735.5   3.55125   64385  1 3 18 16 19 14 6 12 8 2 4 20 9 15 7 13 
empty1600_5        100001   15     ok      6353.01  0.043066     964  1 3 5 2 4 
empty1600_5        100101   15     ok      6226.74  0.065613    1226  1 3 2 5 4 
empty1600_5        100201   15     ok      5479.71   0.06412    1374  1 3 2 5 4 
empty1600_20       100001   60     ok      10185.4  0.724104   10420  1 4 8 14 10 9 2 6 5 18 16 12 3 11 15 17 
empty1600_20       100101   60     ok      8538.21  0.401025   10302  1 9 8 2 6 18 4 5 16 12 3 11 17 15 7 19 2
empty1600_20       100201   60     ok      10346.6  0.428583   11113  1 2 10 14 8 13 20 19 7 12 3 17 15 11 6 1
[demo] 30/30 multi-goal kinodynamic tours found (outputs in /out)
[demo] RESULT: PASS
```

Single-instance mode (`maps/bugtrap1.tri targets/bugtrap_50.txt`): `bugtrap_50 100001 150 ok 12159.7 4.25385 50607`, PASS.

Lengths are in map units, and time [s] is the program's Final_Time (KRRF tree + TSP + guiding). The runs are deterministic per seed: repeated runs gave identical lengths.

## How to reproduce

```
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/ctu-mrs__krrf.git
cd ctu-mrs__krrf
docker build --progress=plain -t osrr/ctu-mrs__krrf:demo .
docker run --rm --name osrr_krrf -v $PWD/out:/out osrr/ctu-mrs__krrf:demo            # benchmark, -e SEEDS=n
docker run --rm --name osrr_krrf -v $PWD/out:/out osrr/ctu-mrs__krrf:demo maps/bigBT.tri targets/bigBT_50.txt 100001
```
Outputs in `out/`: `*.stat`, `*.nodes` (trajectory), `*_out.txt` (LKH tour), `*.stdout`, and `*_final.pdf/png` for the first seed of each instance.

## Limitations / notes

- I did not compare numerically with the paper's tables. The demo uses 3 seeds instead of 100 and only 5/20 targets (50 and 100 work via single-instance mode), and the paper's baselines are not part of the repo.
- The `-amax` value used in the paper is not documented in the repo. The committed benchmark script, as written, cannot succeed for more than one target, and `run_krrf.sh` cannot succeed for more than 10.
- Robot model is chosen at compile time (`typedef CRobotCarLike TGlobalRobot` in test_krrf.cc). Only the car-like model was tested.
- RAPID comes from a third-party mirror of the original UNC 2.01 release. Its RAPID_version.H was not compared with an official copy, because the official download needs a personal request.
- CPU only; the GPU is not used.
- Reviewer note (result changed from success to partial): KRRF builds and finds kinodynamic multi-goal tours on the bundled maps, but the paper's main result is comparative: lower runtime and tour cost than the baseline multi-goal planners, over 100 runs per setting. The baselines are not in the repository, the paper's `-amax` is undocumented, and no figure was compared with the paper's tables, so that claim was not checked.
