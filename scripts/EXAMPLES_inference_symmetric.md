# Examples: inference_symmetric.sh

## Basic Usage

### Example 1: Default parameters (C2 symmetry, 90 residues per chain, 1 design)
```bash
cd /data/stat-opig/kebl8661/asymmetric_RFdiffusion
./scripts/inference_symmetric.sh
```
**Output:** `outputs/symmetric_design_0.pdb` with C2 symmetry (2 chains, 180 total residues)

---

### Example 2: C4 symmetric protein (4 chains, 100 residues each)
```bash
./scripts/inference_symmetric.sh c4 100 1 outputs/c4_design
```
**Output:** `outputs/c4_design_0.pdb` with C4 symmetry (4 chains, 400 total residues)

---

### Example 3: Icosahedral symmetry (60 chains, 10 residues each)
```bash
./scripts/inference_symmetric.sh icosahedral 10 1 outputs/icosahedral_design
```
**Output:** `outputs/icosahedral_design_0.pdb` with icosahedral symmetry (60 chains, 600 total residues)

---

### Example 4: Generate 10 designs with D3 symmetry
```bash
./scripts/inference_symmetric.sh d3 80 10 outputs/d3_ensemble
```
**Output:** `outputs/d3_ensemble_0.pdb` through `outputs/d3_ensemble_9.pdb` (6 chains each, 480 total residues)

---

### Example 5: Tetrahedral symmetry with custom output location
```bash
./scripts/inference_symmetric.sh tetrahedral 50 1 /data/stat-opig/kebl8661/asymmetric_RFdiffusion/outputs/tetrahedral_test
```
**Output:** `outputs/tetrahedral_test_0.pdb` with tetrahedral symmetry (12 chains, 600 total residues)

---

## Using Environment Variables

### Example 6: Set parameters via environment variables
```bash
export SYM=icosahedral
export MONOMER_LEN=10
export NDES=3
export OUTPUT_PREFIX=outputs/my_icosahedral
./scripts/inference_symmetric.sh
```

---

### Example 7: Override environment variables with command line arguments
```bash
export SYM=c2
export MONOMER_LEN=90
# Override SYM and MONOMER_LEN from command line
./scripts/inference_symmetric.sh c6 120 1 outputs/c6_design
# Uses: c6, 120, 1, outputs/c6_design (ignores environment variables)
```

---

## Available Symmetries

- **Cyclic:** `c2`, `c3`, `c4`, `c5`, `c6`, etc. (n chains)
- **Dihedral:** `d2`, `d3`, `d4`, `d5`, etc. (2n chains)
- **Tetrahedral:** `tetrahedral` (12 chains)
- **Octahedral:** `octahedral` (24 chains)
- **Icosahedral:** `icosahedral` (60 chains)

---

## Output Files

After running, you'll get:

1. **Structure files:** `{output_prefix}_0.pdb`, `{output_prefix}_1.pdb`, etc.
2. **Trajectory files (fixed):** `{output_dir}/traj/{output_prefix}_0_Xt-1_traj_fixed.pdb`
3. **Metadata files:** `{output_prefix}_0.trb`, etc.

---

## Trajectory Files

The script automatically fixes trajectory files by:
- Adding `MODEL` records for animation
- Assigning unique chain IDs (A-Z, a-z, 0-9)
- Adding `TER` records between chains

Fixed files are saved as `*_traj_fixed.pdb` and can be loaded in Mol* for animation.

---

## Common Use Cases

### Quick test run (small structure)
```bash
./scripts/inference_symmetric.sh c2 20 1 outputs/test
```

### Production run (large icosahedral structure)
```bash
./scripts/inference_symmetric.sh icosahedral 10 5 outputs/icosahedral_production
```

### Multiple designs for screening
```bash
./scripts/inference_symmetric.sh c4 100 50 outputs/c4_screen
```

---

## Notes

- The total length must be divisible by the number of chains in the symmetry
- Trajectory files are automatically fixed and ready for visualization
- All output files include proper chain IDs and TER records for visualization software

