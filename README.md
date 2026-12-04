# Coarse-Grained Simulation of Notched Tension and Crack Deflection in an Osteon-Inspired Bone Lattice

![LAMMPS](https://img.shields.io/badge/LAMMPS-BPM%20Simulation-blue?style=for-the-badge)
![Structure](https://img.shields.io/badge/Cortical%20Bone-Osteon%20Lattice-black?style=for-the-badge)
![Lattice](https://img.shields.io/badge/8%20Osteons-Cement%20Lines-orange?style=for-the-badge)
![Loading](https://img.shields.io/badge/Notched-Tension%20to%20Fracture-red?style=for-the-badge)
![Model](https://img.shields.io/badge/bpm%2Fspring-Breakable%20Bonds-purple?style=for-the-badge)
![Python](https://img.shields.io/badge/Python-Geometry%20Builder-yellow?style=for-the-badge)
![OVITO](https://img.shields.io/badge/OVITO-Visualization-green?style=for-the-badge)
[![DOI](https://img.shields.io/badge/DOI-10.5281%2Fzenodo.24832748-blue?style=for-the-badge)](https://doi.org/10.5281/zenodo.24832748)
[![License: CC BY-NC 4.0](https://img.shields.io/badge/License-CC%20BY--NC%204.0-lightgrey?style=for-the-badge)](http://creativecommons.org/licenses/by-nc/4.0/)

A coarse-grained **simulation of a notched, osteon-inspired lattice pulled in tension until it breaks**, using LAMMPS. The model is a 2D cross-section of cortical bone.

**How the lattice is built**
- **Matrix.** The interstitial bone between the osteons is a triangular lattice of nodes with spacing 1.
- **Osteons.** Eight osteons are placed at random without overlapping. Each is a set of concentric ring "lamellae" around an empty Haversian canal: the canal radius is 2.5 and the outer lamella radius is 8.5.
- **Cement line.** One extra ring at radius 10 wraps each osteon. Every bond that touches it is its own bond type, so the cement line can be made softer, weaker or stronger than the bone around it.
- **Network.** All nodes are joined by a Delaunay triangulation into a rigid network of breakable springs (BPM package, `bond_style bpm/spring`).
- **Notch.** A notch 30 units long is cut into the left edge at mid-height.

**What the simulation captures**
- the **crack starting at the notch tip** and running across the sample;
- **crack deflection along the cement lines**, when they are weaker than the matrix;
- **crack bridging** by stretched cement-line strands, when they are compliant but not weak;
- the **force peak, the force drop and the work of fracture** for each design;
- the **stress field** (σ_xx, σ_yy, σ_xy and von Mises) at every node and every frame.

The simulation also shows that the cement line decides the toughness. A weak cement line steers the crack but does not toughen the sample. A compliant cement line of matrix-like strength raises the work of fracture by up to 2.3×.

<img width="1920" height="1080" alt="osteo strut crack" src="https://github.com/user-attachments/assets/c5423f58-e25e-4ae9-864f-1fcdef7b14cb" />



---

## Physics

The simulation captures the fracture of a bone-like lattice at the scale of osteons and lamellae:

- **Bonds:** every bond is a breakable linear spring (`bpm/spring`), so the network is elastic until bonds break. There are three bond types: matrix, osteon lamellae and cement line, each with its own stiffness k and critical strain ε_c.
- **Geometry:** a Python script places the osteons and builds the network. There are no external CAD files.
- **Rigidity:** the Delaunay triangulation makes every cell a triangle, so the network is rigid with central springs alone. Edges longer than 1.6 and triangles inside the canals are dropped.
- **Breakage:** a bond breaks for good when its strain |r − r₀| / r₀ reaches ε_c. Its strength is therefore k ε_c r₀.
- **Contact:** nodes that are not bonded repel each other through a purely repulsive, shifted Lennard-Jones (WCA) potential. When a bond breaks, its two nodes start to repel, so the crack faces cannot pass through each other.
- **Damping:** each bond damps only the relative velocity of its two nodes (bond γ). There is no global drag, so a fully separated half carries no force.
- **Loading:** displacement-controlled. The bottom and top grips (rows of nodes within 2 units of each edge) move apart at constant speed, each at `vel`.
- **Boundaries:** x and y are shrink-wrapped and z is periodic (2D). The left and right sides are free.
- **Measurements:**
  - The pulling force is the force the two grips apply, averaged.
  - The opening is the change in distance between the grips.
  - The work of fracture is the area under the force–opening curve.

---

## Loading Rate Regime

Units are LAMMPS `lj`. Lengths are in units of the matrix node spacing a = 1, and node mass m = 1. The matrix bond stiffness is k = 100.

| Process | Time scale (τ) | This simulation |
| --- | --- | --- |
| Fastest node vibration, period | ~0.2–0.3 | Resolved (dt = 0.01, 20–30 steps) |
| Elastic wave across the sample height (80 units, c ≈ 12 a/τ) | ~7 | Yes |
| Loading to the force peak (opening ≈ 0.5–0.7) | 125–180 | Yes |
| Loading to an opening of 3 (default) | 750 | Yes |
| Loading to an opening of 6 (tough cases) | 1,500 | Yes |
| Quasi-static laboratory test | minutes | No |

Loading to the peak takes about 20 wave crossings, so the loading is close to quasi-static. Halving the grip speed (`-var vel 0.001`) changed the peak force by 0.5 % and the work of fracture by 0.7 % (`weak_cl` vs `weak_cl_slow`).

---

## Osteon Lattice

![Stress maps](osteon_stress_maps.png)

The lattice is a rectangle of matrix with eight osteons scattered in it. Each osteon is three things: a canal, lamellae and a cement line.

- **Canal:** an empty hole of radius 2.5 at the osteon centre (no nodes, no triangles).
- **Lamellae:** rings at radii 2.5, 3.5, … 8.5, each with about 2πr nodes and a random start angle.
- **Cement line:** one ring at radius 10. The matrix starts outside radius 10.75.

| Parameter | Script keyword | Default | Role |
| --- | --- | --- | --- |
| Lattice type | `--case` | `osteon` | `plain` = matrix only, `osteon` = with osteons |
| Width | `--W` | 120 | Sample width (x) |
| Height | `--H` | 80 | Sample height (y, loading direction) |
| Osteons | `--n_osteons` | 8 | Number of osteons |
| Canal radius | `--r_canal` | 2.5 | Haversian canal |
| Osteon radius | `--r_osteon` | 9.0 | Lamellae fill up to this radius; the cement line sits at r_osteon + 1 |
| Osteon gap | `--gap` | 3.0 | Smallest matrix gap between two cement lines |
| Notch length | `--notch` | 0.25 | Notch length / W (0.25 → 30 units) |
| Grip thickness | `--grip` | 2.0 | Rows of nodes at the top and bottom that are gripped |
| Random seed | `--seed` | 7 | Osteon layout (11 and 13 were used as repeats) |

The geometry builder prints the number of nodes, the number of bonds of each type, the number of osteons and the bonds per unit area. It also writes the osteon centres to `<out>_osteons.txt`.

---

## Geometry

```
Front view (x-y plane), 120 x 80, 8 osteons (seed 7), units: lattice spacing a

y = 80  ==========================================   <- top grip (moves up at vel)
        |      ( o )        ( o )         ( o )  |
        |  ( o )                                 |
        |=========== notch (30) ->     ( o )     |   <- notch at y = 40, from the left edge
        |      ( o )    ( o )                    |
        |                          ( o )         |
y =  0  ==========================================   <- bottom grip (moves down at vel)
        x = 0                                x = 120

        ( o ) = osteon: canal r = 2.5 | lamellae r = 2.5-8.5 | cement line r = 10
        matrix: triangular lattice, spacing 1, everywhere outside r = 10.75

x: across the crack path
y: loading direction (tension)
Boundary: shrink-wrapped in x and y (s s p), sides free, grips at y_min and y_max
```

- **Lattice:** 120 × 80 units, 2D
- **Osteons (seed 7):** 8, covering about 26 % of the area (cement line included); the canals are about 1.6 %
- **Osteon centres (seed 7):** listed in `runs/osteon_osteons.txt`
- **Notch:** 30 units long, at mid-height, cut by removing the bonds that cross y = 40

### Default System Size

| Component | Type | Count (`osteon`, seed 7) | Count (`plain`) |
| --- | --- | --- | --- |
| Matrix nodes | atom type 1 | 7,252 | 10,604 |
| Osteon lamella nodes | atom type 2 | 1,936 | – |
| Cement-line nodes | atom type 3 | 504 | – |
| Bottom grip / top grip | atom types 4 / 5 | 362 / 241 | 362 / 241 |
| **Total nodes** | - | **10,295** | **11,207** |
| Matrix bonds | bond type 1 | 22,483 | 33,134 |
| Osteon lamella bonds | bond type 2 | 5,256 | – |
| Cement-line bonds | bond type 3 | 1,958 | – |
| **Total bonds** | - | **29,697** | **33,134** |

The molecule ID of each node is its osteon number (1 to 8, 0 = matrix), so OVITO can colour the osteons.

---

## Simulation Phases

| Phase | Run Steps | Grip opening | Description |
| --- | --- | --- | --- |
| Geometry | - | - | Python builds the lattice and writes `osteon.data` / `plain.data` |
| Tension (default) | 75,000 | 0 → 3 | Grips pulled apart at 2 × `vel` = 0.004 per τ |
| Tension (tough cases, `-var dmax 6`) | 150,000 | 0 → 6 | Same, run on until the sample has fully separated |

There is no separate relaxation stage: the lattice is built stress-free (bonds take their rest length from the built geometry) and is loaded straight away. One case takes 33–72 s on 1 core.

---

## Key Event Timeline

There is one dump frame every 2,000 steps, which is an opening of 0.08. The values below are from the sample run `cl30_ec0.08`: a compliant cement line (k = 30) with a strength ratio of 0.8, `dmax 6`. Use `<tag>_force.dat` for your own run.

| Event | Grip opening | MD step | Dump frame |
| --- | --- | --- | --- |
| Grips start moving; the notch tip loads up | 0 | 0 | 0 |
| First bond breaks, at the notch tip | 0.50 | 12,600 | 6 |
| Force peak, 70.98 | 0.72 | 18,000 | 9 |
| Force below half the peak: the crack runs from the notch | 0.74 | 18,600 | 9 |
| Bridging strands keep a force of about 4–23 while the crack opens | 0.8–2.9 | 20,000–72,000 | 10–36 |
| Sample fully separated | 2.91 | ~72,800 | ~36 |
| End of run: 347 bonds broken (142 matrix, 166 osteon, 39 cement), 98.8 % intact | 6.0 | 150,000 | 75 |

---

## Material Parameters

### Bonds (`bond_style bpm/spring`)

| Bond type | Stiffness k (`-var`) | Critical strain ε_c (`-var`) | Strength k ε_c | Damping γ |
| --- | --- | --- | --- | --- |
| 1 Matrix | 100 (`k_m`) | 0.03 (`ec_m`) | 3.0 | 2.0 (`gam`) |
| 2 Osteon lamellae | 100 (`k_o`) | 0.03 (`ec_o`) | 3.0 | 2.0 |
| 3 Cement line | 30 (`k_c`) | 0.04 (`ec_c`) | 1.2 | 2.0 |

The **strength ratio** of the cement line is (k_c ε_c,c) / (k_m ε_c,m). The default cement line has a ratio of 30 × 0.04 / (100 × 0.03) = 0.4, so it is weak. Set `k_c` and `ec_c` to make it compliant, strong or matrix-like.

### Contact and Dynamics

| Parameter | Symbol | Value |
| --- | --- | --- |
| Contact model | - | `lj/cut`, shifted, cut at the minimum: purely repulsive (WCA) |
| Contact energy / size | ε / σ | 1.0 / 0.7 |
| Contact cutoff | r_c | 0.7857 (= 2^(1/6) σ) |
| Contact between bonded nodes | - | Off (`special_bonds lj 0 1 1`); switched on when the bond breaks |
| Node mass | m | 1.0 |
| Timestep | dt | 0.01 |
| Integrator | - | `fix nve` + `fix enforce2d` |
| Grip speed | vel | 0.002 per grip (opening rate 0.004 per τ) |
| Communication cutoff | - | 3.0 (`comm_modify vel yes cutoff 3.0`) |

### Boundary Conditions

| Group | Condition | Description |
| --- | --- | --- |
| `bot` | `velocity -vel` + `fix setforce 0 0 0` | Bottom grip (atom type 4), moves down at constant speed |
| `top` | `velocity +vel` + `fix setforce 0 0 0` | Top grip (atom type 5), moves up at constant speed |
| `mobile` | `fix nve` | All other nodes, free |
| x, y | Shrink-wrapped (s) | Sides free to move in or out |
| z | Periodic, `enforce2d` | 2D model |

---

## Governing Equations

### Osteon Geometry

```
cement-line radius   r_cl = r_osteon + 1                       = 10
lamella rings        r = r_canal, r_canal + 1, ... <= r_osteon = 2.5, 3.5, ... 8.5
nodes per ring       n = max(6, round(2 pi r))
matrix exclusion     no matrix node closer than r_cl + 0.75 to an osteon centre
osteon placement     |c_i - c_j| > 2 r_cl + gap                (random, non-overlapping)
```

### Bond Force and Breaking (`bpm/spring`)

```
F_spring = k (r - r0) w                     r0 = length of the bond as built
F_damp   = - gamma w (n . v_rel) n          only the relative velocity along the bond is damped
w        = LAMMPS smoothing factor, which takes the force to zero as the bond nears breakage

the bond breaks when  |r - r0| / r0 >= eps_c          (strength = k eps_c r0)
```

### Force, Opening, Stress and Work of Fracture

```
H0         = y_cm(top) - y_cm(bottom)                at the start
delta(t)   = y_cm(top) - y_cm(bottom) - H0           grip opening
F(t)       = 0.5 ( -f_top,y + f_bottom,y )           pulling force (> 0 in tension)
W_f        = integral of F d(delta)                  work of fracture, up to the end of the run

per node   sigma_ij = (LAMMPS stress/atom)_ij / A_node,   A_node = sqrt(3)/2   (matrix area per node)
von Mises  sigma_vm = sqrt( sxx^2 - sxx syy + syy^2 + 3 sxy^2 )                (plane stress)
```

Positive stress is tension. On the sample run, the stress summed over the sample agrees with force × grip distance / area to within 1.4 % before the peak. Osteon ring nodes have a slightly different area per node, so the stress inside osteons is approximate (within about 15 %).

---

## Group Definitions

```
bot      <- atom type 4  (nodes with y < 2,      bottom grip, moves down)
top      <- atom type 5  (nodes with y > H - 2,  top grip, moves up)
grips    <- bot + top
mobile   <- all - grips  (integrated with nve)
```

---

## Output Files

| File | Frequency | Content |
| --- | --- | --- |
| `osteon.data`, `plain.data` | once | Lattices (atom_style bond), all three bond types |
| `<name>_osteons.txt` | once | Osteon centres |
| `<tag>_force.dat` | every 200 steps | time, opening, force, intact bonds (total, matrix, osteon, cement) |
| `<tag>.lammpstrj` | every 2,000 steps | id, mol, type, x, y, nbonds, sxx, syy, sxy, von_mises |
| `<tag>_bonds.dump` | every 2,000 steps | Current bond list (id1 id2 type), so broken bonds disappear in OVITO |
| `<tag>_broken.dump` | every 100 steps | Every broken bond: its two atoms, the time and its reference position |
| `<tag>_final.data` | end of run | Final state with the remaining bonds |
| `<tag>.log` | every 500 steps | Full log with thermo output |
| `results_summary.csv` | after all runs | Peak force, work of fracture, broken bonds per type, per case |
| `bone_osteon_tension.png` | after all runs | Crack paths, force curves, work of fracture |
| `osteon_stress_maps.png` | after the sample run | von Mises stress at peak force and after the crack has run |

### Per-Node Quantities in `<tag>.lammpstrj`

| Column | Quantity |
| --- | --- |
| `id` | Node ID |
| `mol` | Osteon number (0 = matrix) |
| `type` | 1 matrix, 2 lamella, 3 cement line, 4 bottom grip, 5 top grip |
| `x y` | Position |
| `nbonds` | Intact bonds of the node (crack faces show up as low values) |
| `sxx syy sxy` | Stress components (tension positive) |
| `von_mises` | von Mises stress (plane stress) |

### Thermo Columns in `<tag>.log`

| Column | Quantity |
| --- | --- |
| `time` | Time (τ) |
| `v_disp` | Grip opening |
| `v_F` | Pulling force |
| `v_nintact` | Intact bonds |
| `c_nbt[1]`, `c_nbt[2]`, `c_nbt[3]` | Intact matrix, osteon and cement-line bonds |

---

## Repository Structure

```
osteon_lattice/
|
|-- make_osteon_lattice.py     # Builds the osteon or plain lattice (osteon.data, plain.data, _osteons.txt)
|-- osteon_tension.in          # Main LAMMPS script (grips, notched tension, stress, outputs)
|-- run_ubuntu.sh              # One-command pipeline for Ubuntu / WSL (checks, build, MPI, all cases)
|-- run_all.sh                 # Plain list of every LAMMPS command behind the figure
|-- results_summary.csv        # One row per case
|-- README.md                  # This file
|
|-- bone_osteon_tension.png    # Crack paths, force curves, work of fracture (all cases)
|-- osteon_stress_maps.png     # von Mises maps of the sample run
|-- sample_run/                # One finished run (cl30_ec0.08, named compliant_cl_0.8), ready for OVITO
|-- force_curves/              # <tag>_force.dat of all 12 cases
|-- ovito_colormaps/           # Extra colour maps for OVITO (light green start, fine-detail maps)
```

---

## How to Run

### Requirements

- LAMMPS with the **BPM** and **MOLECULE** packages, optionally built with MPI: <https://www.lammps.org>. Tested with LAMMPS 22 Jul 2025.
- Python 3 with numpy and scipy
- OpenMPI or MPICH, for parallel runs
- OVITO for visualization: <https://www.ovito.org>

The `lmp` from `sudo apt install lammps` may lack BPM. The official pip wheel includes it:

```
sudo apt install -y python3-venv
python3 -m venv ~/lmpenv
source ~/lmpenv/bin/activate          # repeat in every new terminal
pip install lammps mpich numpy scipy
```

Or build LAMMPS once:

```
cmake ../cmake -D BUILD_MPI=on -D PKG_BPM=on -D PKG_MOLECULE=on -D PKG_EXTRA-MOLECULE=on
make -j 14 && sudo cp lmp /usr/local/bin/lmp
```

### Step 1: Choose the lattice

```
python3 make_osteon_lattice.py --case osteon --seed 7 --out osteon.data
python3 make_osteon_lattice.py --case plain  --out plain.data
```

Useful variations:

```
--n_osteons 12                         # denser osteon packing (lower --gap if they do not fit)
--r_osteon 7                           # smaller osteons
--notch 0                              # no notch: the crack starts at the weakest place
--seed 11                              # another random osteon layout
--W 200 --H 120                        # larger sample, fewer edge effects
```

### Step 2: Run the simulation

Full pipeline in one line (checks, geometry, all 12 cases):

```
bash run_ubuntu.sh all                 # all 12 cases, one after another
JOBS=4 bash run_ubuntu.sh all          # 4 cases at once, 1 core each
JOBS=3 NP=4 bash run_ubuntu.sh all     # 3 cases at once, 4 MPI processes each
bash run_ubuntu.sh                     # only the sample case
bash run_ubuntu.sh weak_cl             # one named case
```

Or step by step:

```
python3 make_osteon_lattice.py --case osteon --out osteon.data
mpirun -np 14 lmp -in osteon_tension.in -var data osteon.data -var tag weak_cl -var k_c 30 -var ec_c 0.04
```

Change the cement line, rate or run length without editing the script:

```
lmp -in osteon_tension.in -var data osteon.data -var tag cl30_ec0.08 -var k_c 30 -var ec_c 0.08 -var dmax 6
lmp -in osteon_tension.in -var data osteon.data -var tag slow -var vel 0.001 -var nout 4000
```

Keep JOBS × NP at or below your core count (`nproc`). Each case has only about 10,000 nodes in 2D, so beyond 4–8 MPI processes the gain is small. For all 12 cases, running several at once (JOBS) uses 14 cores better.

### Step 3: Visualize in OVITO

1. `File > Load File` and select `osteon.data` (LAMMPS data, atom style **bond**).
2. `Add modification > Load trajectory` and select `<tag>.lammpstrj`.
3. **Untick the Bonds visual element.** The data file's bonds never break, so they would draw stretched lines across the crack.
4. Add **Color coding** with `von_mises` (or `syy` for the opening stress). Click **Adjust range (all frames)**, then lower the end value to about 2, so a few crack-tip nodes do not wash out the rest. For the maps in `ovito_colormaps/`, choose **Image** as the gradient and load the PNG.
5. Set the particle radius to about 0.5 so the field looks continuous.
6. Other views:
   - **Molecule Identifier** colours each osteon (0 = matrix).
   - `nbonds` shows the crack faces as low values.
   - A second **Load trajectory** with `<tag>_bonds.dump`, mapped to the bond topology, shows only the intact bonds in each frame.

For the sample run, frame 9 is the force peak and frames 10–36 show the crack running.

---

## What to Look for in Results

### Crack Start at the Notch

Stress concentrates at the notch tip from the first frames. In the sample run the first bond breaks at an opening of 0.50 (frame 6). The force peaks at 0.72 (frame 9), and the force then falls by half within one frame as the crack runs.

### Crack Deflection Along a Weak Cement Line

With a weak cement line (strength ratio 0.4), the crack leaves its straight path and follows the cement lines around the osteons. About 70 % of the broken bonds are cement bonds (72 % in layout 1, 66 % and 36 % in layouts 2 and 3).

### Crack Bridging by a Compliant Cement Line

With cement bonds 0.3× as stiff as the matrix but at least 0.8× as strong, stretched strands that still hold compliant cement bonds bridge the crack behind its tip. The force decays slowly instead of dropping to zero, and the sample separates only at an opening of 2.9–5.9 instead of about 2.

### Stress Field

`osteon_stress_maps.png` shows von Mises stress in the sample run, at the force peak and after the crack has run:
- **At the peak**, the stress is highest ahead of the notch tip, inside the osteons that lie in the crack's path.
- **After the crack has run**, it has cut through those osteons, not around them; only 11 % of the broken bonds are cement bonds in this case. The rest of both halves has unloaded.

### Effect of the Cement Line

One simulation per case, all from `results_summary.csv`:

| Version | Cement k | Strength ratio | Peak force | Work of fracture | Cement share of broken bonds |
| --- | --- | --- | --- | --- | --- |
| Plain matrix (no osteons) | – | – | 72.56 | 32.85 | – |
| Weak cement line (default) | 30 | 0.4 | 56.09 | 31.63 | 72 % |
| Matrix-like cement line | 100 | 1.0 | 71.94 | 38.31 | 17 % |
| Compliant cement line | 30 | 0.6 | 72.40 | 37.66 | 29 % |
| Compliant cement line (sample run) | 30 | 0.8 | 70.98 | 51.16 | 11 % |
| Compliant cement line | 30 | 1.0 | 74.53 | 55.52 | 9 % |
| Compliant cement line | 30 | 1.5 | 74.55 | 74.25 | 3 % |

**Repeat layouts (seeds 11 and 13):**

| Cement line | Work of fracture (seeds 11, 13) |
| --- | --- |
| Weak | 32.47, 34.29 |
| Matrix-like | 34.42, 46.65 |

Across the three layouts, the matrix-like cement line ranges from 34 to 47, so the layout matters a lot.

What the table shows:
- A weak cement line steers the crack but leaves the work of fracture at the plain-lattice level, and it lowers the peak force by about 23 %.
- A compliant cement line raises the work of fracture steadily with its strength, up to 2.3× the plain lattice at a strength ratio of 1.5, with no loss of peak force.

### Rate Check

| Case | Peak force | Work of fracture |
| --- | --- | --- |
| `weak_cl`, vel = 0.002 | 56.09 | 31.63 |
| `weak_cl_slow`, vel = 0.001 | 55.82 | 31.42 |

The difference is 0.5 % in peak force and 0.7 % in work of fracture.

---

## Common Errors and Fixes

| Error or symptom | Cause | Fix |
| --- | --- | --- |
| `MISSING style: bpm/spring` from `run_ubuntu.sh` | LAMMPS built without BPM (common with `apt install lammps`) | Use the pip wheel in `~/lmpenv` or rebuild with `-D PKG_BPM=on` |
| `ERROR: Unrecognized fix style` … `update/special/bonds` | This LAMMPS version updates special bonds by itself | Leave the line out (the input already does) |
| Crack faces pass through each other in old LAMMPS | LAMMPS 2022–2023 needs `fix update/special/bonds` | `run_ubuntu.sh` adds it automatically when your LAMMPS has it |
| `ERROR: Bond atoms missing` | Ghost cutoff shorter than a stretched bond in MPI runs | Keep `comm_modify vel yes cutoff 3.0` |
| `WARNING: Communication cutoff ... shorter than a bond length based estimate` | Same cause | Same fix |
| LAMMPS header printed 14 times, files overwritten | `mpirun` and `lmp` use different MPI libraries, so 14 serial copies start | Use the `mpirun` that matches your `lmp` (`run_ubuntu.sh` checks this) |
| `not enough slots` from mpirun | Fewer cores than `-np` | `NP=$(nproc) bash run_ubuntu.sh` |
| Stretched lines across the crack in OVITO | Bonds drawn from the data file, which never break | Untick **Bonds**, or load `<tag>_bonds.dump` |
| An osteon looks unconnected ("floating") in OVITO | **Create bonds** cutoff too short for the ring spacing | Use the bonds in the data file, or a Create bonds cutoff of 1.6 |
| Colour map shows almost nothing | A few crack-tip nodes set the range | Lower the end value of Color coding to about 2 |
| `$'\r': command not found` | Windows line endings | `sed -i 's/\r$//' run_ubuntu.sh` or `dos2unix *.sh *.py *.in` |
| `externally-managed-environment` from pip | Ubuntu blocks system-wide pip | Use the `~/lmpenv` virtual environment |
| `could not place all osteons` | Too many or too large osteons for the box | Lower `--n_osteons` or `--gap`, or enlarge `--W --H` |
| Force stays above zero at the end of the run | The sample has not separated yet (tough cement line) | Run longer: `-var dmax 6` |

---

## Extending the Model

| Extension | What to change |
| --- | --- |
| Statistics over layouts | Repeat each case with 5 or more `--seed` values |
| Rate convergence | Repeat with `-var vel 0.001`, `0.0005` |
| Plasticity | `bond_style bpm/spring/plastic` instead of `bpm/spring` |
| Stronger or weaker osteons | `-var k_o`, `-var ec_o` |
| Osteon density and size | `--n_osteons`, `--r_osteon`, `--gap` |
| No notch, or notch through an osteon | `--notch 0`, or move the notch height in the builder |
| Mixed-mode loading | Give the grips an x velocity as well |
| Cyclic loading and fatigue | Reverse the grip speed after a chosen opening |
| 3D osteons (cylinders) | Extrude the rings along z and use `bpm/rotational` beams |
| Mapping to real bone | Set the spacing (lamella thickness), matrix modulus and strength, then scale the outputs |

---

## Citation

If you use this code in your research, please cite:

```
@software{mishra_2026_osteon_lattice,
  author    = {Mishra, Akshansh},
  title     = {Coarse-Grained Simulation of Notched Tension and Crack
               Deflection in an Osteon-Inspired Bone Lattice},
  year      = {2026},
  publisher = {Zenodo},
  doi       = {10.5281/zenodo.24832748},
  url       = {https://doi.org/10.5281/zenodo.24832748}
}
```

Plain text citation:

> Mishra, A. (2026). *Coarse-Grained Simulation of Notched Tension and Crack Deflection in an Osteon-Inspired Bone Lattice* [Computer software]. Zenodo. <https://doi.org/10.5281/zenodo.24832748>

Please also cite the BPM package:

> J. T. Clemmer, J. M. Monti, J. B. Lechman, "A soft departure from jamming: the compaction of deformable granular matter under high pressures", *Soft Matter* 20, 1702-1718 (2024). doi:10.1039/D3SM01373A

---

## Author

**Akshansh Mishra**
GitHub: <https://github.com/akshansh11>

---

## License

<a rel="license" href="http://creativecommons.org/licenses/by-nc/4.0/"><img alt="Creative Commons Licence" style="border-width:0" src="https://i.creativecommons.org/l/by-nc/4.0/88x31.png" /></a><br />
This work is licensed under a <a rel="license" href="http://creativecommons.org/licenses/by-nc/4.0/">Creative Commons Attribution-NonCommercial 4.0 International License</a>.

You are free to:

- **Share**: copy and redistribute the material in any medium or format
- **Adapt**: remix, transform, and build upon the material

Under the following terms:

- **Attribution**: You must give appropriate credit to Akshansh Mishra and provide a link to this repository
- **NonCommercial**: You may not use the material for commercial purposes

Copyright 2026 Akshansh Mishra. All rights reserved for commercial use.
