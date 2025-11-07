#!/usr/bin/env python
"""
PyMOL script to visualize icosahedral structure with proper cartoon representation
Usage: pymol view_icosahedral.py
"""

# Load the structure
load samples/icosahedral_0_correct.pdb

# Set cartoon representation
cartoon automatic

# Color by chain (each of the 60 chains will get a different color)
color by chain, all

# Show cartoon, hide everything else
show cartoon
hide lines
hide sticks
hide spheres

# Set a nice view
orient

# Optional: Color chains in groups for better visualization
# Group 1: A-Z (26 chains) - blue shades
# Group 2: a-z (26 chains) - red shades  
# Group 3: 0-7 (8 chains) - green shades

print("Icosahedral structure loaded with 60 chains!")
print("Use 'show cartoon' and 'color by chain' if needed")


