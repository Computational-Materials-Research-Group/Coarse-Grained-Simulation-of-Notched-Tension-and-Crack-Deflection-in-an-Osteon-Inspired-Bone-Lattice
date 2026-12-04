#!/usr/bin/env bash
# Osteon-inspired lattice: build the lattices and run the LAMMPS cases on Ubuntu / WSL.
#
#   cd /mnt/d/extras/osteon_lattice
#   bash run_ubuntu.sh            # one sample case (compliant cement line, ~1-2 min)
#   bash run_ubuntu.sh all        # every case in the summary figure (12 runs)
#   NP=14 bash run_ubuntu.sh      # one case on 14 MPI processes (mpirun -np 14 lmp ...)
#   JOBS=4 bash run_ubuntu.sh all # 4 cases at the same time, 1 core each
#   JOBS=3 NP=4 bash run_ubuntu.sh all   # 3 cases at a time, 4 MPI processes each
#   LMP=/path/to/lmp MPIRUN=/path/to/mpirun bash run_ubuntu.sh   # pick executables
# Keep JOBS x NP at or below your number of cores (nproc).
#
# Output goes to ./runs/ (data files) and ./runs/out/ (one set of files per case).
set -euo pipefail
cd "$(dirname "$0")"
HERE="$(pwd)"
MODE="${1:-sample}"
JOBS="${JOBS:-1}"
NP="${NP:-1}"

# ---------- 1. find LAMMPS ----------
if [[ -z "${LMP:-}" ]]; then
  for c in lmp lmp_serial lmp_mpi lmp_stable; do
    if command -v "$c" >/dev/null 2>&1; then LMP="$(command -v "$c")"; break; fi
  done
fi
if [[ -z "${LMP:-}" ]]; then
  echo "ERROR: no LAMMPS executable found (tried lmp, lmp_serial, lmp_mpi, lmp_stable)."
  echo "Install one with the BPM package, see the README section 'Getting LAMMPS with BPM'."
  exit 1
fi
# a pip-installed LAMMPS keeps its MPI library inside the virtual environment
if [[ -n "${VIRTUAL_ENV:-}" ]]; then export LD_LIBRARY_PATH="$VIRTUAL_ENV/lib:${LD_LIBRARY_PATH:-}"; fi
echo "LAMMPS: $LMP"
HELP="$("$LMP" -h 2>/dev/null || true)"
VERSION="$(echo "$HELP" | grep -m1 "Large-scale" | sed 's/.*Simulator - //' || true)"
echo "Version: $VERSION"

# ---------- 2. check the styles this model needs ----------
missing=0
for style in bpm/spring nbond/atom count/type stress/atom; do
  if ! echo "$HELP" | tr -s ' ' '\n' | grep -qx "$style"; then
    echo "MISSING style: $style"; missing=1
  fi
done
if [[ $missing -eq 1 ]]; then
  cat <<'EOF'

This LAMMPS build lacks the BPM package (bond_style bpm/spring, compute nbond/atom).
Quickest fix on Ubuntu/WSL: a Python virtual environment with the official LAMMPS wheel,
which includes BPM:

    sudo apt install -y python3-venv
    python3 -m venv ~/lmpenv
    source ~/lmpenv/bin/activate
    pip install lammps mpich numpy scipy
    cd /mnt/d/extras/osteon_lattice
    bash run_ubuntu.sh

(Activate it again with 'source ~/lmpenv/bin/activate' in every new terminal.)
Or build LAMMPS yourself with: cmake ... -D PKG_BPM=yes -D PKG_EXTRA-MOLECULE=yes
EOF
  exit 1
fi

# older LAMMPS (2022-2023) needs fix update/special/bonds so broken bonds start feeling contact
INPUT="$HERE/osteon_tension.in"
if echo "$HELP" | tr -s ' ' '\n' | grep -qx "update/special/bonds"; then
  echo "This LAMMPS has fix update/special/bonds: adding it to a copy of the input."
  sed 's|^# (this LAMMPS version updates special lists for broken BPM bonds by itself)$|fix             upd all update/special/bonds|' \
      osteon_tension.in > runs_input_patched.in
  INPUT="$HERE/runs_input_patched.in"
fi

# ---------- 2b. MPI ----------
LMPCMD="$LMP"
if (( NP > 1 )); then
  if [[ -z "${MPIRUN:-}" ]]; then
    if [[ -n "${VIRTUAL_ENV:-}" && -x "$VIRTUAL_ENV/bin/mpirun" ]]; then MPIRUN="$VIRTUAL_ENV/bin/mpirun"
    else MPIRUN="$(command -v mpirun || true)"; fi
  fi
  [[ -n "$MPIRUN" ]] || { echo "ERROR: NP=$NP but no mpirun found (sudo apt install openmpi-bin, or set MPIRUN=...)"; exit 1; }
  # if mpirun and lmp use different MPI libraries, every process runs its own serial copy
  # (and they overwrite each other's files): LAMMPS then prints its help once per process
  nhelp=$("$MPIRUN" -np 2 "$LMP" -h 2>/dev/null | grep -c "Large-scale" || true)
  if [[ "$nhelp" != "1" ]]; then
    echo "ERROR: $MPIRUN and $LMP do not use the same MPI library ($nhelp separate copies started)."
    echo "  apt LAMMPS (lmp from /usr/bin) goes with /usr/bin/mpirun (OpenMPI)."
    echo "  pip LAMMPS in ~/lmpenv goes with ~/lmpenv/bin/mpirun (MPICH): activate the venv first."
    echo "  Or set both:  LMP=... MPIRUN=... NP=$NP bash run_ubuntu.sh"
    exit 1
  fi
  LMPCMD="$MPIRUN -np $NP $LMP"
  echo "MPI: $MPIRUN, $NP processes per case"
fi
cores=$(nproc 2>/dev/null || echo 1)
if (( JOBS * NP > cores )); then echo "WARNING: JOBS x NP = $((JOBS*NP)) is more than the $cores cores here; runs will be slower."; fi

# ---------- 3. Python for the lattice generator ----------
PY="${PYTHON:-python3}"
if ! "$PY" -c "import numpy, scipy" 2>/dev/null; then
  echo "ERROR: $PY needs numpy and scipy:  sudo apt install -y python3-numpy python3-scipy"
  echo "       (or inside a virtual environment: pip install numpy scipy)"
  exit 1
fi

# ---------- 4. build the lattices ----------
mkdir -p runs/out
cd runs
[[ -f plain.data      ]] || "$PY" "$HERE/make_osteon_lattice.py" --case plain  --out plain.data
[[ -f osteon.data     ]] || "$PY" "$HERE/make_osteon_lattice.py" --case osteon --seed 7  --out osteon.data
[[ -f osteon_s11.data ]] || "$PY" "$HERE/make_osteon_lattice.py" --case osteon --seed 11 --out osteon_s11.data
[[ -f osteon_s13.data ]] || "$PY" "$HERE/make_osteon_lattice.py" --case osteon --seed 13 --out osteon_s13.data
cd out

# ---------- 5. the cases: tag | data file | extra LAMMPS variables ----------
CASES_ALL=$(cat <<'EOF'
plain|../plain.data|
strong_cl|../osteon.data|-var k_c 100 -var ec_c 0.03
weak_cl|../osteon.data|-var k_c 30 -var ec_c 0.04
weak_cl_slow|../osteon.data|-var k_c 30 -var ec_c 0.04 -var vel 0.001 -var nout 4000
cl30_ec0.06|../osteon.data|-var k_c 30 -var ec_c 0.06
cl30_ec0.08|../osteon.data|-var k_c 30 -var ec_c 0.08 -var dmax 6.0
cl30_ec0.10|../osteon.data|-var k_c 30 -var ec_c 0.10 -var dmax 6.0
cl30_ec0.15|../osteon.data|-var k_c 30 -var ec_c 0.15 -var dmax 6.0
strong_cl_s11|../osteon_s11.data|-var k_c 100 -var ec_c 0.03 -var dmax 6.0
weak_cl_s11|../osteon_s11.data|-var k_c 30 -var ec_c 0.04
strong_cl_s13|../osteon_s13.data|-var k_c 100 -var ec_c 0.03 -var dmax 6.0
weak_cl_s13|../osteon_s13.data|-var k_c 30 -var ec_c 0.04
EOF
)
case "$MODE" in
  sample) CASES="cl30_ec0.08|../osteon.data|-var k_c 30 -var ec_c 0.08 -var dmax 6.0" ;;
  all)    CASES="$CASES_ALL" ;;
  *)      CASES="$(echo "$CASES_ALL" | grep "^$MODE|" || true)"
          [[ -n "$CASES" ]] || { echo "Unknown case '$MODE'. Use: sample, all, or one of:"; echo "$CASES_ALL" | cut -d'|' -f1; exit 1; } ;;
esac

run_one() {
  IFS='|' read -r tag data extra <<<"$1"
  echo "[$(date +%H:%M:%S)] start $tag"
  # shellcheck disable=SC2086
  if $LMPCMD -in "$INPUT" -var data "$data" -var tag "$tag" $extra -log "$tag.log" -screen none; then
    echo "[$(date +%H:%M:%S)] done  $tag  (peak force: $(awk 'NR>1{if($3>m)m=$3}END{printf "%.2f", m}' "${tag}_force.dat"))"
  else
    echo "[$(date +%H:%M:%S)] FAILED $tag: see runs/out/$tag.log (last lines below)"; tail -5 "$tag.log"
  fi
}
export -f run_one; export LMP LMPCMD INPUT
N=$(echo "$CASES" | grep -c . || true)
echo "Running $N case(s), $JOBS at a time, in $(pwd)"
echo "$CASES" | xargs -d '\n' -P "$JOBS" -I{} bash -c 'run_one "$@"' _ {}

echo
echo "Finished. Files per case in runs/out/:"
echo "  <tag>_force.dat      grip opening vs force (plot columns 2 and 3)"
echo "  <tag>.lammpstrj      trajectory with nbonds, sxx, syy, sxy, von_mises (open in OVITO)"
echo "  <tag>_broken.dump    every broken bond;  <tag>_final.data  final state"
echo "OVITO: load ../osteon.data (or ../plain.data), then Load trajectory -> <tag>.lammpstrj,"
echo "       untick Bonds, Color coding -> von_mises."
