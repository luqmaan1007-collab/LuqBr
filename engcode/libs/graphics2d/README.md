# ENGCODE.Graphics2D

Native 2D library contract.

Planned API:
- create and close a native window
- clear the screen and set a background
- draw rectangles, circles, lines and text
- load, draw and animate sprites and textures
- keyboard, mouse and controller input
- frame timing, cameras, layers and collision helpers

Backend target: SDL2 + OpenGL. The library is intended to be linked into native executables; it is not a browser canvas wrapper.

Example target syntax (planned):
```eng
use Graphics2D
open a game window titled "First Game" sized 960 by 540
set the background to "navy"
show the sprite "player.png" at the center
start the game
```
