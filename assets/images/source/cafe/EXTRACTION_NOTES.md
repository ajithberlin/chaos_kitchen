# Café reference extraction notes

- Source: `cafe_reference_atlas.png`, the supplied café reference converted to
  a clean atlas source with the image-generation tool.
- The source had an opaque light checkerboard rather than a genuine alpha
  channel. `build_cafe_reference_tiles.py` flood-fills neutral light pixels
  from each crop edge; enclosed cream/white object pixels are preserved.
- Reference prop rectangles are recorded in `REF_BOXES` in the build script.
  Props are cropped, scaled with nearest-neighbour sampling, centered in a
  32×32 cell, and bottom-anchored two pixels above the cell edge.
- Floor tiles are authored procedurally so they repeat cleanly. Legacy
  cooking/dish sprites are retained for gameplay compatibility and fill the
  remaining atlas slots with the reference-derived pastry and drink sprites.
- Final atlas: `../../tiles/cafe_dishes_tiles.png`, 512×128, 16 columns × 4
  rows, 64 occupied 32×32 cells.
