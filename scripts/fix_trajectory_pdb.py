#!/usr/bin/env python3
"""
Fix trajectory PDB files by:
1. Adding MODEL records before each model
2. Assigning unique chain IDs to all chains
3. Adding TER records between chains
4. Reversing frame order (frame 50 becomes frame 1, frame 49 becomes frame 2, etc.)
   This makes the animation go from final structure to noisy structure
"""

import sys
import string
import os
import glob

def fix_trajectory_file(input_file, output_file=None, overwrite=True):
    """
    Fix a trajectory PDB file by adding MODEL records, fixing chain IDs, and reversing frame order.
    
    Args:
        input_file: Path to input trajectory PDB file
        output_file: Path to output file (if None and overwrite=True, overwrites input; if None and overwrite=False, creates _fixed version)
        overwrite: If True, overwrite the original file; if False, create a new _fixed file
    """
    if output_file is None:
        if overwrite:
            # Create temporary file, then replace original
            output_file = input_file + '.tmp'
        else:
            output_file = input_file.replace('.pdb', '_fixed.pdb')
    
    # Generate chain IDs: A-Z, a-z, 0-9 (62 total, enough for most symmetries)
    chain_id_chars = list(string.ascii_uppercase) + list(string.ascii_lowercase) + list(string.digits)
    
    with open(input_file, 'r') as f:
        lines = f.readlines()
    
    # First pass: collect all models (separated by ENDMDL or start/end of file)
    models = []
    current_model = []
    header_lines = []
    footer_lines = []
    in_model = False
    
    i = 0
    while i < len(lines):
        line = lines[i]
        
        # Collect header lines (before first ATOM)
        if not in_model and not line.startswith('ATOM') and not line.startswith('HETATM'):
            header_lines.append(line)
        
        # Start of a new model
        if line.startswith('ATOM') or line.startswith('HETATM'):
            if not in_model:
                # New model starting
                if current_model:
                    models.append(current_model)
                current_model = []
                in_model = True
            current_model.append(line)
        elif line.startswith('ENDMDL'):
            if in_model:
                current_model.append(line)
                models.append(current_model)
                current_model = []
                in_model = False
        elif in_model:
            # Lines within a model
            current_model.append(line)
        
        i += 1
    
    # Add last model if exists
    if current_model:
        models.append(current_model)
    
    # Collect footer lines (after last ENDMDL)
    if models:
        # Footer would be anything after the last model
        pass
    
    # REVERSE the order of models (frame 50 becomes frame 1, etc.)
    models = list(reversed(models))
    
    # Determine atoms_per_chain from first model
    atoms_per_chain = None
    if models and models[0]:
        for line in models[0]:
            if line.startswith('ATOM'):
                test_chain = line[21]
                prev_resnum = None
                atom_count = 0
                for test_line in models[0]:
                    if test_line.startswith('ATOM'):
                        current_chain = test_line[21]
                        try:
                            current_resnum = int(test_line[22:26].strip())
                        except:
                            current_resnum = 999
                        if current_chain != test_chain:
                            break
                        if prev_resnum is not None and current_resnum < prev_resnum - 5:
                            break
                        prev_resnum = current_resnum
                        atom_count += 1
                    elif test_line.startswith('TER'):
                        break
                atoms_per_chain = atom_count if atom_count > 0 else 40
                break
    
    # Second pass: write models with proper formatting
    output_lines = []
    
    # Write header lines
    for line in header_lines:
        if not line.startswith('END'):
            output_lines.append(line)
    
    # Process each model
    for model_num, model_lines in enumerate(models, 1):
        output_lines.append(f'MODEL        {model_num:4d}\n')
        
        current_chain_idx = -1
        atoms_in_current_chain = 0
        atoms_in_current_model = 0
        current_chain_id = None
        
        for line in model_lines:
            if line.startswith('ATOM') or line.startswith('HETATM'):
                # New chain every atoms_per_chain atoms
                if atoms_in_current_chain == 0:
                    current_chain_idx += 1
                    if current_chain_idx >= len(chain_id_chars):
                        current_chain_id = 'X'
                    else:
                        current_chain_id = chain_id_chars[current_chain_idx]
                
                # Replace chain ID
                modified_line = list(line)
                modified_line[21] = current_chain_id
                output_lines.append("".join(modified_line))
                
                atoms_in_current_chain += 1
                atoms_in_current_model += 1
                
                # Add TER at end of each chain
                if atoms_in_current_chain >= atoms_per_chain:
                    resname = line[17:20].strip()
                    resnum = line[22:26].strip()
                    ter_line = f"TER   {atoms_in_current_model:5d}      {resname:3s} {current_chain_id}{resnum:>4s}\n"
                    output_lines.append(ter_line)
                    atoms_in_current_chain = 0
            elif line.startswith('ENDMDL'):
                # Add TER for last chain of model if needed
                if current_chain_id is not None and atoms_in_current_chain > 0:
                    resname = "GLY"
                    resnum = "10"
                    if output_lines and output_lines[-1].startswith('ATOM'):
                        last_line = output_lines[-1]
                        resname = last_line[17:20].strip()
                        resnum = last_line[22:26].strip()
                    ter_line = f"TER   {atoms_in_current_model:5d}      {resname:3s} {current_chain_id}{resnum:>4s}\n"
                    output_lines.append(ter_line)
                output_lines.append(line)
            else:
                # Other lines in model (comments, etc.)
                output_lines.append(line)
    
    # Add final END if not present
    if not output_lines or not output_lines[-1].strip() == 'ENDMDL':
        if output_lines and not any(l.startswith('END') for l in output_lines[-5:]):
            output_lines.append('END\n')
    
    with open(output_file, 'w') as f:
        f.writelines(output_lines)
    
    # If overwriting, replace original file with fixed version
    if overwrite and output_file.endswith('.tmp'):
        import shutil
        final_file = input_file
        shutil.move(output_file, final_file)
        output_file = final_file
    
    num_chains = current_chain_idx + 1 if current_chain_idx >= 0 else 0
    print(f'Fixed {output_file} with {len(models)} models (reversed) and {num_chains} chains per model')
    return output_file


def main():
    """Main function to fix trajectory files."""
    if len(sys.argv) < 2:
        print("Usage: fix_trajectory_pdb.py <input_file> [output_file]")
        print("   or: fix_trajectory_pdb.py <output_prefix>  (fixes all *_traj.pdb files)")
        sys.exit(1)
    
    input_arg = sys.argv[1]
    
    # If it's a directory or prefix, find all trajectory files
    if os.path.isdir(input_arg) or '*' in input_arg:
        # Find all trajectory files
        if os.path.isdir(input_arg):
            pattern = os.path.join(input_arg, '*_traj.pdb')
        else:
            pattern = input_arg
        
        traj_files = glob.glob(pattern)
        if not traj_files:
            print(f"No trajectory files found matching: {pattern}")
            sys.exit(1)
        
        for traj_file in traj_files:
            fix_trajectory_file(traj_file, overwrite=True)
    else:
        # Single file
        output_file = sys.argv[2] if len(sys.argv) > 2 else None
        overwrite = True if output_file is None else False
        fix_trajectory_file(input_arg, output_file, overwrite=overwrite)


if __name__ == '__main__':
    main()

