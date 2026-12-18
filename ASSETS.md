<!--
SPDX-FileCopyrightText: 2026 Wyvern Browser contributors
SPDX-License-Identifier: CC-BY-4.0
-->
# Assets

## Wyvern Browser default app icon, build 216 onward (assets/icon/wyvern-wings-icon*)

Licensed CC-BY-4.0, except that no trademark rights are granted (see TRADEMARKS.md).
Provenance: original vector art (white 3/4 overlapping wing outlines on a subtle
top-to-bottom-to-top #292B2F to #060608 dark gradient), approved as the new default app icon.
No third-party art is used.

Files: wyvern-wings-icon.svg and wyvern-wings-icon-1024.png (full-bleed master),
wyvern-wings-icon-macos.svg and wyvern-wings-icon-macos-1024.png (macOS squircle master).
scripts/make-icns.sh scales the macOS squircle master into every AppIcon.icns slot.
The earlier wyvern-head files below remain the source of the alternate Dock icons.

## Earlier Wyvern Browser app icon (assets/icon/wyvern-icon*)

Licensed CC-BY-4.0, except that no trademark rights are granted (see TRADEMARKS.md).
Provenance: Initial concept generated with Grok Imagine (SpaceXAI) from text prompts and
a prior Grok-generated reference; Created with Grok. The shipped SVG was traced
(potrace, seven flat tones) and cleaned up from the Grok output by a human contributor,
who also recolored the eyes and tongue and made the simplified small-size variant.
AI-generated elements may not be eligible for copyright protection; copyright is claimed
only in the human edits.

Files: wyvern-icon.svg (master), wyvern-icon-small.svg (16–32 px master) and PNG renders
at 16, 32, 64, 128, 256, 512 and 1024 px. The full license text is in LICENSES/CC-BY-4.0.txt.

`scripts/make-icon-variants.py` derives three 512 px alternates from `wyvern-icon-1024.png`
(Graphite, Hermes, Neon) into `Resources/IconVariants/`. The master files in this folder
are not modified. Each alternate has a `.license` sidecar with the same CC-BY-4.0 terms.

Ink, Cobalt, Porcelain, and Slate are four more 512 px alternates in `Resources/IconVariants/`.
They are hand-finished renders derived from the Wyvern icon, not output of that script.
App icon © 2026 Wyvern Browser contributors, CC-BY-4.0. Derived from the Wyvern icon.
