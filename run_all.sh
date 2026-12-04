#!/bin/bash
# Every case behind bone_osteon_tension.png and results_summary.csv.
# Run from this folder; needs lmp (with BPM) on the PATH, python3 with numpy+scipy.
set -e
mkdir -p runs/main && cd runs
python3 ../make_osteon_lattice.py --case plain  --out plain.data
python3 ../make_osteon_lattice.py --case osteon --seed 7  --out osteon.data
python3 ../make_osteon_lattice.py --case osteon --seed 11 --out osteon_s11.data
python3 ../make_osteon_lattice.py --case osteon --seed 13 --out osteon_s13.data
cd main
IN=../../osteon_tension.in
lmp -in $IN -var data ../plain.data  -var tag plain                                   -screen none
lmp -in $IN -var data ../osteon.data -var tag strong_cl    -var k_c 100 -var ec_c 0.03 -screen none
lmp -in $IN -var data ../osteon.data -var tag weak_cl      -var k_c 30  -var ec_c 0.04 -screen none
lmp -in $IN -var data ../osteon.data -var tag weak_cl_slow -var k_c 30  -var ec_c 0.04 -var vel 0.001 -var nout 4000 -screen none
lmp -in $IN -var data ../osteon.data -var tag cl30_ec0.06  -var k_c 30  -var ec_c 0.06 -screen none
for ec in 0.08 0.10 0.15; do
  lmp -in $IN -var data ../osteon.data -var tag cl30_ec$ec -var k_c 30 -var ec_c $ec -var dmax 6.0 -screen none
done
for s in 11 13; do
  lmp -in $IN -var data ../osteon_s$s.data -var tag strong_cl_s$s -var k_c 100 -var ec_c 0.03 -var dmax 6.0 -screen none
  lmp -in $IN -var data ../osteon_s$s.data -var tag weak_cl_s$s   -var k_c 30  -var ec_c 0.04 -screen none
done
