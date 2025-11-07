#!/bin/bash

if [ $# -eq 0 ]; then
    echo "ERROR: No arguments provided."
    echo "Usage: $0 <arg1> specifies number of aprtial diffusion timesteps"
    exit 1
fi

ts="${1:-20}"
ndes="${2:-100}"

source /data/stat-opig/kebl8116/miniconda3/etc/profile.d/conda.sh

for i in $(seq 2 107); do
    DATA_DIR="/data/stat-opig/kebl8116/HOGROAST/data"
    row=$(tail -n +2 "${DATA_DIR}/Jain et al 2016/train_fvs.csv" | sed -n "${i}p") # get row id as task id
    IFS=',' read -r name VH VL Tm Fv cluster split <<< "$row" # split csv row into variables
    light=$VL
    heavy=$VH
    echo "Running partial diffusion on antibody $name"

    clh=${#heavy}
    cll=${#light}
    echo $VL
    echo $cll
    echo $VH
    echo $clh


    OUTDIR="/data/stat-opig/kebl8116/diffusion_ensembles/${name}"
    if [ ! -d $OUTDIR ]; then
        mkdir $OUTDIR
    fi

    if [ ! -f "${OUTDIR}/${name}.pdb" ]; then
        conda deactivate
        conda activate immunebuilder
        python /data/stat-opig/kebl8116/HOGROAST/scripts/run_immunebuilder.py --name $name --heavy $heavy --light $light --outdir $OUTDIR
    fi

    conda deactivate
    conda activate torch-gpu

    # run RFdiffusion
    python /data/stat-opig/kebl8116/RFdiffusion/scripts/run_inference.py \
        inference.output_prefix=${OUTDIR}/${name}_$ts \
        inference.input_pdb=${OUTDIR}/${name}.pdb \
        "contigmap.contigs=[${clh}-${clh}/0 ${cll}-${cll}]" \
        inference.num_designs=$ndes \
        diffuser.partial_T=$ts
        #        "contigmap.contigs=[${clh}-${clh}/0 106-106]" \

    conda deactivate

    # Now process the generated diffusion pdbs as they will all be chain A
    # and need splitting into H and L
    conda activate hogroast

    for j in $(seq 1 $((${ndes} - 1))); do
        if [ ! -f "${OUTDIR}/${name}_${ts}_${j}processed.pdb" ]; then  
            python /data/stat-opig/kebl8116/HOGROAST/scripts/process_diffusion_pdb.py --pdb "${OUTDIR}/${name}_${ts}_${j}.pdb"
        fi
    done
 
    conda deactivate

    # organoise
    find "$OUTDIR" -type f -name '*processed.pdb' | while read -r file; do
        base=$(basename "$file")
        number=$(echo "$base" | awk -F'_' '{print $2}')
    done

    if [[ "$number" =~ ^[0-9]+$ ]]; then
        dest_dir="$OUTDIR/$number"
        mkdir -p "$dest_dir"
        mv "$file" "$dest_dir/"
    fi

done

exit 0