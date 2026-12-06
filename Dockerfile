# KRRF: Kinodynamic Rapidly-Exploring Random Forest for multi-goal motion planning
# (RA-L 2024, ctu-mrs/krrf) -- headless replication image.
#
# Build (from the repo root):
#   docker build --progress=plain -t osrr/ctu-mrs__krrf:demo .
# Run the default demo = mini-benchmark with the paper's parameters (car-like robot,
# 5 maps x {5,20} targets x 3 seeds; KRRF forest + LKH TSP + guided tour), ~1 min:
#   docker run --rm --name osrr_krrf -v $PWD/out:/out osrr/ctu-mrs__krrf:demo
#   (SEEDS=<n> via -e to change the number of seeds; final-route PDF/PNG in /out)
# Single instance (args forwarded to docker/run_demo.sh: MAP TARGETS [SEED]):
#   docker run --rm --name osrr_krrf osrr/ctu-mrs__krrf:demo maps/bugtrap1.tri targets/bugtrap_50.txt
# Interactive:
#   docker run --rm -it --name osrr_krrf --entrypoint bash osrr/ctu-mrs__krrf:demo
#
# Notes:
#  * The RAPID 2.01 collision library (UNC) is not bundled upstream and the UNC
#    download now goes through a request form; we fetch the unmodified RAPID201
#    sources from a public GitHub mirror (vistalab/dwi-tools-source, pinned commit)
#    and rename *.C -> *.cc as expected by src/libs/rapid/Makefile.
#  * LKH-2.0.10 (TSP solver) is bundled upstream in src/libs/LKH.
#  * LKH's empty SRC/OBJ directory is not tracked in git; created before `make lkh`.
#  * `make CXX=g++` avoids the Makefile's ccache dependency.
#  * CPU only, no GPU needed.
FROM ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential ca-certificates curl git pkg-config \
        libsdl1.2-dev libsdl-gfx1.2-dev libsdl-image1.2-dev libgsl-dev \
        libcairo2-dev libflann-dev liblz4-dev \
        python3 python3-numpy python3-matplotlib poppler-utils \
    && rm -rf /var/lib/apt/lists/*

COPY . /opt/krrf
WORKDIR /opt/krrf/src

# RAPID 2.01 from a public mirror (pinned)
ARG RAPID_COMMIT=1c35565358271662a520cd69d7d1511d02339437
RUN set -e; base=https://raw.githubusercontent.com/vistalab/dwi-tools-source/${RAPID_COMMIT}/RAPID201; \
    cd libs/rapid; \
    for f in RAPID.H RAPID_private.H RAPID_version.H matvec.H moments.H obb.H overlap.H; do curl -fsSL -o $f $base/$f; done; \
    for f in RAPID build collide overlap; do curl -fsSL -o $f.cc $base/$f.C; done; \
    ls -la

ARG MAKE_JOBS=3
RUN make -j${MAKE_JOBS} CXX=g++ all > /tmp/build_krrf.log 2>&1 || (tail -n 60 /tmp/build_krrf.log; exit 1); \
    test -x test_krrf
# LKH's empty SRC/OBJ dir is not tracked in git (present in the bundled .tgz)
RUN mkdir -p libs/LKH/LKH-2.0.10/SRC/OBJ \
    && make -j${MAKE_JOBS} CXX=g++ lkh > /tmp/build_lkh.log 2>&1 || (tail -n 60 /tmp/build_lkh.log; exit 1); \
    test -x LKH

COPY docker/run_demo.sh /opt/krrf/docker/run_demo.sh
RUN chmod +x /opt/krrf/docker/run_demo.sh
ENTRYPOINT ["/opt/krrf/docker/run_demo.sh"]
