# Graphics Lab

Run this scene to compare Mink's 2× render target with direct rendering. Press **P** to freeze a frame and **Space** to switch rendering modes while keeping all geometry and colors the same. The thin grid, fan of diagonal lines and moving circles make the edges easy to compare.

The scene uses half-pixel rectangles, translucent layers and a batched circle primitive. The display uses direct rendering when its renderer cannot allocate the 2× target.
