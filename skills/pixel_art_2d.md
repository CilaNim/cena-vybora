# Skill: 2D Pixel Art Pipeline & Godot 4 Rendering

Unified reference merged and deduplicated from:
- `haxqer/godot-skill` (`pixel_art.md`)
- `mjasnikovs/godot-pixel-art` (`SKILL.md`, `reference/godot.md`, `reference/color.md`, `reference/sprites.md`)
- `mankidev/codixel` (`SKILL.md`)

## 1. Godot 4 Pixel-Perfect Configuration

Target base resolution: `640 x 360` (16:9 landscape; clean 2× scale at 720p, 3× at 1080p).

- `display/window/size/viewport_width=640`
- `display/window/size/viewport_height=360`
- `display/window/stretch/mode="canvas_items"`
- `display/window/stretch/aspect="expand"` (prevents black pillarboxes on 20:9 phones; parallax backgrounds tile horizontally past 640px)
- `rendering/textures/canvas_textures/default_texture_filter=0` (`Nearest`, zero blur)
- `rendering/2d/snap/snap_2d_transforms_to_pixel=true`
- `rendering/2d/snap/snap_2d_vertices_to_pixel=true`
- Texture import settings: `compress/mode=0` (Lossless), `mipmaps/generate=false`, `size_limit=0`.

## 2. Strict Palette Discipline (16-Color Fixed Palette)

Never introduce off-palette colors, blurred alpha gradients, or uncontrolled anti-aliasing.

- **Shadows / UI:** `#181425` (outline/night), `#262b44` (panel bg), `#3a4466` (mid-plane), `#5a6988` (fog/asphalt), `#8b9bb4` (steel/hints), `#e4e8f0` (primary text).
- **Warm Earth / Character:** `#3e2731` (hair/shoes/trunks), `#733e39` (brick), `#b86f50` (ochre/skin shadow), `#e4a672` (skin light/lamplight).
- **Accents / Semantics:** `#feae34` (amber/sunset/gold), `#fee761` (lit windows), `#63c74d` (positive/health), `#3e8948` (foliage), `#e43b44` (negative/alert), `#2ce8f5` (cyan/freedom/rain).
- **Hue-shifted ramps:** shift shadows toward cool `#181425`/`#262b44` and highlights toward warm `#e4a672`/`#fee761`. Never shade purely by darkening RGB uniformly.
- **Ordered dithering:** use 2×2 or 4×4 Bayer dithering sparingly for sky transitions; never dither small sprites or UI icons.

## 3. Sprite Sheet Authoring & Readability

- **Silhouette first:** readable at 1× scale against all 5 backgrounds (`dawn`, `day`, `evening`, `night`, `sunset`).
- **Dark outlines:** 1 px outline in `#181425` separates hero and icons from mid-ground layers.
- **Consistent pixel density:** draw hero characters on a `32 x 32` grid and upscale `2x` Nearest to `64 x 64` frames so pixels feel chunky and legible on phone screens.
- **Sheet layout:** horizontal strip `256 x 64`, 4 frames of `64 x 64` (`hframes=4, vframes=1`):
  - Frame 0–1: `idle` subtle breathing (1 px vertical torso shift, arm sway).
  - Frame 2–3: `walk` clear stride cycle (opposite leg/arm swing, head bob).
- **Zero floating pixels / orphan noise:** clean curves, avoid jagged L-corner doubles except intentional outlines, validate every RGBA pixel against the 16-color palette (or `alpha == 0`).

## 4. Multi-Layer Parallax Backgrounds (`640 x 200`)

Split every scene mood into 3 seamless horizontal layers:
1. `sky` (opaque `640 x 200`): sky ramp, Bayer dithering, distant horizon, moon/sun/clouds. Scrolls slowest (`~8–12 px/s`).
2. `mid` (transparent sky `640 x 200`): buildings, trees, bridge trusses, lit windows. Scrolls medium (`~24–32 px/s`).
3. `ground` (transparent sky `640 x 200`): asphalt/alley path, benches, poles, lamps, railings. Scrolls fastest (`~50–64 px/s`).

- **Seamless wrap:** ensure left edge (`x=0`) matches right edge (`x=639`) on all repeating elements and draw layers tiled across `ceil(viewport_width / 640) + 1` copies using integer pixel offsets (`roundf(offset)`).
- **Value separation:** keep mid/sky contrast muted (`#262b44`–`#5a6988`) so the hero silhouette and lit accents (`#feae34`, `#fee761`, `#2ce8f5`) pop cleanly.

## 5. Crisp Pixel Fonts & Cyrillic

- Never leave default smoothed font rendering in a pixel-art game.
- Use a native bitmap/pixel Cyrillic font (e.g., GNU Unifont `unifont.otf`, 8×16 native pixel grid covering full Cyrillic plus `↑`/`↓` glyphs).
- Import with `antialiasing=0`, `hinting=0`, `subpixel_positioning=0`, `multichannel_signed_distance_field=false`, and `allow_system_fallback=true`.
- Keep UI labels at native multiples (`16 px` for crisp 1:1 glyphs, `32 px` for title).

## 6. Automated Pixel QA

- Validate exact dimensions (`256x64` hero, `640x200` layers, `16x16` icons) in the generator script.
- Assert zero off-palette RGB values for every opaque pixel.
- Render a contact sheet preview and inspect it visually before declaring assets ready.
