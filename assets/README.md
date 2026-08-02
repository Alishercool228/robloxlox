# assets/

Binary Roblox models that get sliced into per-instance `.rbxm` files at build
time (so they diff better in git and Rojo can serve them).

Drop these `.rbxm` files here — each is optional, the build skips any that are
missing:

| File             | Root folder name | Sliced into          | Mounts at         |
| ---------------- | ---------------- | -------------------- | ----------------- |
| `static.rbxm`    | `World`          | `static_gen/`        | `Workspace.World` |
| `templates.rbxm` | `Templates`      | `templates_gen/`     | `ReplicatedStorage.Templates` |
| `lighting.rbxm`  | (objects/Folder) | `lighting_gen/`      | `Lighting`        |

The `*_gen/` folders are generated build output and are gitignored. To re-slice
after changing a `.rbxm`, just save it while `lune run dev` is running (the
watcher picks it up) or run the matching `scripts/build_*.luau`.

Upload images/audio with [`asphalt`](https://github.com/jacktabscode/asphalt)
(already in the toolchain) and reference the returned asset ids from your config
files in `src/shared/constants/`.

## Autotile atlases

`scripts/build_autotile.luau` reads `assets/autotile.json` when it exists and
generates `src/shared/constants/AutotileAtlas.luau`. This does not crop PNG
files; it records named atlas rectangles and normalized UV coordinates for
EditableMesh.

Copy `assets/autotile.example.json` to `assets/autotile.json`, replace the image
asset ids / sizes / region names, then run:

```bash
lune run scripts/build_autotile.luau
```

`lune run build` and `lune run dev` also run the autotile build automatically.
The step is skipped when `assets/autotile.json` is missing.

Use it as a general named-region atlas. Each set can point at a different Roblox
image asset and can use its own `tileSize`. `atlasSize` is required when you want
generated UVs.

```json
{
  "output": "src/shared/constants/AutotileAtlas.luau",
  "uvInset": 1,
  "sets": {
    "terrain_256": {
      "texture": "rbxassetid://PASTE_TERRAIN_TILESET_ASSET_ID",
      "tileSize": [256, 256],
      "atlasSize": [1024, 1024],
      "regions": {
        "terrain_grass_center": { "cell": [0, 0], "size": [1, 1] },
        "terrain_sand_center": { "cell": [1, 0], "size": [1, 1] },
        "terrain_blend_large": { "cell": [0, 1], "size": [2, 2], "uvInset": 2 }
      }
    }
  }
}
```

`uvInset` moves generated UVs inward by the given number of pixels. Use it when
atlas tiles bleed into neighboring tiles on EditableMesh faces. It can be set at
the root, set, or region level.

`tileSize` can also be a single number, e.g. `"tileSize": 256`. `cell` and
`size` are measured in that set's `tileSize` units. Use pixel rectangles when a
region is not aligned to the tile grid:

```json
{
  "regions": {
    "decor_crate_small": [0, 0, 96, 96]
  }
}
```

Region names should be globally unique across all sets. The generated atlas also
contains a flat `regions` table so gameplay or mesh-generation code can use
`AutotileAtlas.regions.terrain_grass_center` directly.

EditableMesh usage:

```lua
local Autotile = require("@shared/utils/Autotile")
local AutotileAtlas = require("@shared/constants/AutotileAtlas")

local region = AutotileAtlas.regions.terrain_grass_center
local uvIds = Autotile.addRegionUVs(editableMesh, region)

Autotile.applyUVsToFace(editableMesh, faceA, { v00, v10, v11 }, uvIds, {
	"topLeft",
	"topRight",
	"bottomRight",
})

Autotile.applyUVsToFace(editableMesh, faceB, { v00, v11, v01 }, uvIds, {
	"topLeft",
	"bottomRight",
	"bottomLeft",
})
```

`texture` is stored on each region for your own material setup; UV assignment
only controls which part of the atlas a face reads from.

If you already have full 4-way mask tiles, use `layout`. When no `regions`,
`layout`, or `tiles` are supplied, the default layout is this 4x4 mask grid:

```txt
isolated  n   e   ne
s         ns  es  nes
w         nw  ew  new
sw        nsw esw nesw
```

`origin` is measured in atlas cells. Use `originPixels` when a set starts at an
exact pixel coordinate instead.
