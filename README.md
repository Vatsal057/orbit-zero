# ORBIT ZERO

An open-world space adventure in low Earth orbit, built in Godot 4.7.2.
First-person, single-player, persistent shuttle as home, 6DoF zero-gravity
movement and physics object interaction. All craft and crew names are
fictional. No NASA endorsement or affiliation.

## Open it

1. Download Godot 4.7.2 (macOS universal, Windows, or Linux) from
   godotengine.org.
2. In Godot, Import `godot/project.godot`.
3. Press Play (F5).

The full project documentation is in `godot/README.md`. The docs-vs-build
audit is `godot/GAP_AUDIT.md`, the council review is
`godot/COUNCIL_REVIEW.md`, and the docs-derived function inventory is
`FUNCTION_INVENTORY.md`. Verification screenshots are in `verification/`
and council evidence in `council/`.

## Motion capture

Four crew animation clips (wave, glide, talk, react) and the EVA
reach/inspect clip are baked from real motion-capture data, with the
floating idle kept procedural (no idle clip exists in the source set).

Source: Bandai Namco Research Motion Dataset 1, fetched as BVH from
`github.com/BandaiNamcoResearchInc/Bandai-Namco-Research-Motiondataset`.
Licence: Creative Commons Attribution-NonCommercial 4.0 International
(CC BY-NC 4.0). The clips were modified for zero gravity: root
translation stripped, leg motion damped. Commercial use needs separate
permission from the rights holder.

Citation: Kobayashi et al. 2023, arXiv:2306.08861.

The unmodified BVH files, the baking script, and the full manifest are
in `godot/tools/mocap_sources/` and `godot/tools/bake_mocap.py`.

## Status

Built and checked on a Linux VM with software rendering. The shipped
harness (`godot/tests/harness.gd`) passes 243 checks. Frame rate and the
real-GPU look still need judging on a Mac with a real GPU. Multiplayer
and VR are excluded: multiplayer is marked P3 / not MVP in the design
docs, and VR is an open question only.
