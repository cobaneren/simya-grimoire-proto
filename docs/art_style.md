# Simya Grimoire — Art Style Guide

Reuse the `STYLE` block below **word for word** for every new asset prompt.

## STYLE
Original hand-drawn 2D dark-fantasy art with a storybook-occult mood. Clean dark brown-black outlines, thicker on characters than on scenery. Flat colors with one soft cel-shading step and light painted texture. No white borders, no 3D, no pixel art. Chunky rounded shapes, cute but unsettling, glowing pale-yellow eyes. Muted earthy browns, deep teal and navy shadows, moss green, stone grey, bone white. Bright accents only for the hero and magic. Tilted 3/4 top-down view, soft oval shadows.

## Character & World Prompts Reference
- **HERO:** tiny wizard, huge pointed bright blue hat, face black in shadow with two glowing yellow eyes, mustard-yellow and teal patchwork coat, small brown boots, crooked spiral staff.
- **ENEMIES:**
  - Weak swarm: horned one-eyed slime
  - Fast runner: hooded crow
  - Tank: skull-faced deer
  - Ranged: toothy fat toad
- **WORLD:** gloomy forest ritual clearing, cracked rune stones, twisted roots, blue mushrooms, candles, bones, broken stone walls at the edges, open center.

## Technical Rules
- Each character sprite is a single separate PNG with a truly transparent background (no white halo, no magenta fringe).
- One image per character; animate in Godot code (bounce, squash & stretch, horizontal flip, hit flash).
- Ground tile is a seamless opaque tileable texture.
