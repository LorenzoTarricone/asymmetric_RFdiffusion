#!/bin/bash
# Script to run symmetric diffusion inference and fix output trajectory files
# Usage: ./inference_symmetric.sh [symmetry] [monomer_length] [num_designs] [output_prefix]

set -e
set -o pipefail

# Get script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

# Default parameters (can be overridden via command line or environment)
SYM="${1:-${SYM:-c2}}"                    # symmetry: cN, dN, tetrahedral, octahedral, icosahedral
MONOMER_LEN="${2:-${MONOMER_LEN:-90}}"   # desired monomer length (residues per chain)
NDES="${3:-${NDES:-1}}"                   # number of designs to sample
USER_OUTPUT_PREFIX="${4:-${OUTPUT_PREFIX:-symmetric_design}}"

# Create date-based folder structure (YYYY-MM-DD/HH-MM-SS)
DATE_FOLDER=$(date +%Y-%m-%d)
TIME_FOLDER=$(date +%H-%M-%S)
OUTPUT_BASE_DIR="outputs/${DATE_FOLDER}/${TIME_FOLDER}"

# Extract just the filename from user's output prefix (remove any directory path)
BASE_OUTPUT_PREFIX=$(basename "${USER_OUTPUT_PREFIX}")
OUTPUT_PREFIX="${OUTPUT_BASE_DIR}/${BASE_OUTPUT_PREFIX}"

### -------- compute total contig length from symmetry -----------
# determine number of subunits implied by SYM
parse_symmetry_subunits() {
  s="$1"
  if [[ "$s" =~ ^c([0-9]+)$ ]]; then
    echo "${BASH_REMATCH[1]}"
  elif [[ "$s" =~ ^d([0-9]+)$ ]]; then
    n=${BASH_REMATCH[1]}
    echo $((2 * n))
  elif [[ "$s" == "tetrahedral" ]]; then
    echo 12
  elif [[ "$s" == "octahedral" ]]; then
    echo 24
  elif [[ "$s" == "icosahedral" ]]; then
    echo 60
  else
    echo "0"
  fi
}

SUBUNITS=$(parse_symmetry_subunits "${SYM}")
if [ "${SUBUNITS}" -eq 0 ]; then
  echo "Error: unknown symmetry '${SYM}'. Use cN (e.g. c4), dN (e.g. d3), or tetrahedral/octahedral/icosahedral."
  exit 1
fi

# total residues in the oligomer
TOTAL_LEN=$(( MONOMER_LEN * SUBUNITS ))

echo "=========================================="
echo "Symmetric Diffusion Inference"
echo "=========================================="
echo "Symmetry: ${SYM}"
echo "Subunits: ${SUBUNITS}"
echo "Monomer length: ${MONOMER_LEN}"
echo "Total contig length: ${TOTAL_LEN}"
echo "Number of designs: ${NDES}"
echo "Output location: ${OUTPUT_BASE_DIR}"
echo "Output prefix: ${OUTPUT_PREFIX}"
echo "=========================================="

### -------- environment and conda activation -----------
# allow conda activation to run without failing on unset vars
set +u
source /data/stat-opig/kebl8661/miniconda3/etc/profile.d/conda.sh
conda activate torch-gpu
set -u

# create output dir if missing (date/time structure)
mkdir -p "${OUTPUT_BASE_DIR}"
OUTPUT_DIR=$(dirname "${OUTPUT_PREFIX}")

export HYDRA_FULL_ERROR=1

# Suppress Python warnings (FutureWarning, UserWarning from dependencies)
# These warnings come from PyTorch, DGL, and other dependencies, not from our code
export PYTHONWARNINGS="ignore::FutureWarning,ignore::UserWarning:torch,ignore::UserWarning:dgl,ignore::UserWarning:e3nn"

### -------- run RFdiffusion (unconditional symmetric sampling) -----------
echo ""
echo "Running RFdiffusion inference..."
echo ""

OPTS=(
  --config-name symmetry
  inference.symmetry="${SYM}"
  "contigmap.contigs=['${TOTAL_LEN}']"
  inference.output_prefix="${OUTPUT_PREFIX}"
  inference.num_designs="${NDES}"
  inference.write_trajectory=true
)

# Run with warning suppression - filter out dependency warnings but keep important logs
python -W ignore::FutureWarning -W ignore::UserWarning "${PROJECT_DIR}/RFdiffusion/scripts/run_inference.py" "${OPTS[@]}" 2>&1 | \
  grep -vE "(FutureWarning|UserWarning|TypedStorage|custom_fwd|custom_bwd|autocast|weights_only|deprecated)" || true

### -------- fix trajectory files -----------
echo ""
echo "Fixing trajectory PDB files..."

# Find trajectory files in the output directory
TRAJ_DIR="${OUTPUT_DIR}/traj"
if [ -d "${TRAJ_DIR}" ]; then
    # Fix all trajectory files (overwrites original with fixed version)
    for traj_file in "${TRAJ_DIR}"/*_traj.pdb; do
        if [ -f "${traj_file}" ]; then
            echo "Fixing: ${traj_file}"
            python3 -W ignore "${SCRIPT_DIR}/fix_trajectory_pdb.py" "${traj_file}"
            # Remove any _fixed files if they exist (shouldn't happen with overwrite=True, but just in case)
            if [ -f "${traj_file%.pdb}_fixed.pdb" ]; then
                rm -f "${traj_file%.pdb}_fixed.pdb"
            fi
        fi
    done
else
    echo "Warning: Trajectory directory not found: ${TRAJ_DIR}"
fi

echo ""
echo "=========================================="
echo "Inference complete!"
echo "Output location: ${OUTPUT_BASE_DIR}"
echo "Output files:"
echo "  Structure: ${OUTPUT_PREFIX}_*.pdb"
echo "  Trajectories: ${TRAJ_DIR}/*_traj.pdb (fixed and ready for visualization)"
echo "=========================================="

exit 0

