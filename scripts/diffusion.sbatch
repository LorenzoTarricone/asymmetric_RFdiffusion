#!/bin/bash
# Submit with: sbatch scripts/diffusion.sbatch

#SBATCH --job-name=diffusion_sym
#SBATCH --partition=short
#SBATCH --nodes=1
#SBATCH --clusters=htc
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=10
#SBATCH --gres=gpu:1
#SBATCH --time=00:30:00
#SBATCH --output=/data/stat-opig/%u/asymmetric_RFdiffusion/slurm-output/%j.out
#SBATCH --error=/data/stat-opig/%u/asymmetric_RFdiffusion/slurm-output/%j.err

ts=$(date +%Y%m%d_%H%M%S)   # timestamps the job start in Europe/London
orig_out="/data/stat-opig/${USER}/asymmetric_RFdiffusion/slurm-output/${SLURM_JOB_ID}.out"
orig_err="/data/stat-opig/${USER}/asymmetric_RFdiffusion/slurm-output/${SLURM_JOB_ID}.err"

dated_out="/data/stat-opig/${USER}/asymmetric_RFdiffusion/slurm-output/${ts}_${SLURM_JOB_ID}.out"
dated_err="/data/stat-opig/${USER}/asymmetric_RFdiffusion/slurm-output/${ts}_${SLURM_JOB_ID}.err"

# create a symlink so both names point to the same file (doesn't break Slurm FD)
ln -s "${orig_out}" "${dated_out}" 2>/dev/null || true
ln -s "${orig_err}" "${dated_err}" 2>/dev/null || true

# optional: print to logs where the file is
echo "Log files: ${orig_out}  (alias ${dated_out})"
echo "Err files: ${orig_err}  (alias ${dated_err})"

set -e
set -o pipefail

# Prevent running directly; require sbatch
if [ -z "${SLURM_JOB_ID:-}" ]; then
  echo "This script must be submitted with: sbatch scripts/diffusion.sbatch"
  exit 1
fi

### -------- User parameters (override as env vars) -----------
# Example overrides when submitting:
# MONOMER_LEN=90 SYM=c4 NDES=1 TS=20 WRITE_TRAJ=true sbatch scripts/diffusion.sbatch

MONOMER_LEN="${MONOMER_LEN:-90}"   # desired monomer length (residues per chain)
SYM="${SYM:-c2}"                   # symmetry: cN, dN, tetrahedral, octahedral, icosahedral
NDES="${NDES:-1}"                  # number of designs to sample (start with 1)
TS="${TS:-}"                       # partial_T (diffusion steps); leave empty to use config default
FINAL_STEP="${FINAL_STEP:-}"       # inference.final_step override; leave empty to use config default
NOISE_FRAME="${NOISE_FRAME:-}"     # denoiser.noise_scale_frame override
NOISE_CA="${NOISE_CA:-}"           # denoiser.noise_scale_ca override
WRITE_TRAJ="${WRITE_TRAJ:-true}"   # inference.write_trajectory flag (true/false)
NAME="${NAME:-symdesign}"          # output name prefix
OUTDIR="/data/stat-opig/kebl8661/asymmetric_RFdiffusion/outputs"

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

echo "Symmetry: ${SYM}"
echo "Subunits: ${SUBUNITS}"
echo "Monomer length: ${MONOMER_LEN}"
echo "Total contig length (passed to contigmap.contigs): ${TOTAL_LEN}"
echo "Designs: ${NDES}"
if [ -n "${TS}" ]; then echo "partial_T (TS): ${TS}"; fi
if [ -n "${FINAL_STEP}" ]; then echo "final_step: ${FINAL_STEP}"; fi
if [ -n "${NOISE_FRAME}" ]; then echo "noise_scale_frame: ${NOISE_FRAME}"; fi
if [ -n "${NOISE_CA}" ]; then echo "noise_scale_ca: ${NOISE_CA}"; fi
echo "Write trajectory: ${WRITE_TRAJ}"
echo "Output dir: ${OUTDIR}"

### -------- environment and conda activation -----------
# allow conda activation to run without failing on unset vars
set +u
source /data/stat-opig/kebl8661/miniconda3/etc/profile.d/conda.sh
conda activate torch-gpu
set -u

# create output dir if missing
mkdir -p "${OUTDIR}"

export HYDRA_FULL_ERROR=1

### -------- run RFdiffusion (unconditional symmetric sampling) -----------
# contigmap.contigs expects the TOTAL number for de-novo symmetric design
# Build optional overrides
OPTS=(
  --config-name symmetry
  inference.symmetry="${SYM}"
  "contigmap.contigs=['${TOTAL_LEN}']"
  inference.output_prefix="${OUTDIR}/${NAME}_${MONOMER_LEN}len_${SYM}"
  inference.num_designs="${NDES}"
  inference.write_trajectory="${WRITE_TRAJ}"
)

if [ -n "${TS}" ]; then
  OPTS+=(diffuser.partial_T="${TS}")
fi
if [ -n "${FINAL_STEP}" ]; then
  OPTS+=(inference.final_step="${FINAL_STEP}")
fi
if [ -n "${NOISE_FRAME}" ]; then
  OPTS+=(denoiser.noise_scale_frame="${NOISE_FRAME}")
fi
if [ -n "${NOISE_CA}" ]; then
  OPTS+=(denoiser.noise_scale_ca="${NOISE_CA}")
fi

python /data/stat-opig/kebl8661/asymmetric_RFdiffusion/RFdiffusion/scripts/run_inference.py "${OPTS[@]}"

exit 0