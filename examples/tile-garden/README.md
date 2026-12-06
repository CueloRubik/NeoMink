# Tile Garden

Run `neomink run --trusted examples/tile-garden`. Use the arrows to move, R to reset and Escape to close. Follow the illuminated markers in order. The camera follows the explorer. Movement stops at the first solid tile in each direction and slides along obstacles on diagonal input.

Edit `assets/garden.csv` for terrain or `assets/canopy.csv` for the foreground. Grass is frame 0, stone is frame 1, water is frame 2, and foliage is frame 4. Stone and water block movement. Foliage draws over the explorer and can be crossed. Use -1 for an empty cell.

Edit `assets/checkpoints.csv` to change their order and world-space rectangles.
