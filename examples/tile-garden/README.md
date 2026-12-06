# Tile Garden

Run `neomink run --trusted examples/tile-garden`. Move with the arrow keys, WASD, the left stick or the D-pad. Press R or the bottom face button to reset, and Escape or Back to close. Follow the illuminated markers in order. Press Tab or the top face button to switch between Garden and Canal. Switching resets the current attempt. Each course keeps its own record and ghost. Press M or the left face button to show or hide the minimap. It marks the camera area, the explorer, the next checkpoint and the ghost when one is active. Press P or Start to pause. Use the arrows or D-pad and Enter or the bottom face button to choose an option. You can also click the menu. The camera follows the explorer. The timer starts when the explorer moves and stops at the last checkpoint. Your fastest time remains after restart. When a saved run has replay data, a blue ghost follows that previous route while you attempt the course. Movement stops at the first solid tile in each direction and slides along obstacles on diagonal input.

Edit `assets/garden.csv` for terrain or `assets/canopy.csv` for the foreground. Grass is frame 0, stone is frame 1, water is frame 2, and foliage is frame 4. Stone and water block movement. Foliage draws over the explorer and can be crossed. Use -1 for an empty cell.

Edit `assets/checkpoints.csv` or `assets/canal.csv` to change checkpoint order and world-space rectangles.

Edit `assets/controls.csv` to customize bindings. Use the controller assigned to slot 1.

Open **Display settings** from the pause menu to show or hide the minimap and ghost. The M shortcut also saves the minimap setting. Settings apply to both courses and carry over between launches.

Each checkpoint compares your elapsed time against the corresponding time from your fastest completed attempt. An older record starts showing comparisons after you set a new best with this version.
