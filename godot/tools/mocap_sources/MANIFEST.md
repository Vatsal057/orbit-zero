# Motion-capture sources

All motion data in this folder is from the Bandai Namco Research Motion
Dataset 1, fetched 7 Dec 2026 as individual BVH files (plain text) from
the official repository:

- Repository: https://github.com/BandaiNamcoResearchInc/Bandai-Namco-Research-Motiondataset
- Files: `dataset/Bandai-Namco-Research-Motiondataset-1/data/dataset-1_*_normal_001.bvh`
- License: **CC BY-NC 4.0** (Creative Commons Attribution-NonCommercial
  4.0 International). Non-commercial use only, with attribution.
  Commercial use needs separate permission from Bandai Namco Research Inc.
- Citation requested by the dataset authors:
  Kobayashi, Liao, Inoue, Yojima, Takahashi (2023), "Motion Capture
  Dataset for Practical Use of AI-based Motion Editing and Stylization",
  arXiv:2306.08861.
- The BVH files here are UNMODIFIED copies of the downloaded files.
  The clips were MODIFIED when baked: root translation stripped, leg
  motion damped, loops blended (see `bake_mocap.py`). That modified
  form is what ships in `assets/animations/astronaut_library.res`.

## Clips used (normal style only)

| File | Used for | Frames |
|---|---|---|
| `dataset-1_byebye_normal_001.bvh` | `wave` (chosen over `bye`: right-arm swing 52.2 deg vs 38.2 deg, measured in `bake_mocap.py`) | 121 |
| `dataset-1_respond_normal_001.bvh` | `talk` | 106 |
| `dataset-1_guide_normal_001.bvh` | `reach_inspect` (EVA worker) | 86 |
| `dataset-1_walk-back_normal_001.bvh` | `react` (step-back) | 31 |
| `dataset-1_walk_normal_001.bvh` | `glide` (arm/torso motion only; legs damped, translation stripped) | 195 |
| `dataset-1_bye_normal_001.bvh` | NOT used (kept for reference; `byebye` measured as the stronger wave) | 111 |

`dataset-1_bye_normal_001.bvh` is kept in this folder unmodified for
reference only; no animation in the shipped library is baked from it.

## What is NOT mocap

- `idle_float` stays procedural (hand-posed in
  `tools/generate_animations.gd`). Neither Bandai dataset contains an
  idle clip.
- No skeleton retargeting was used. BVH joint rotations were baked onto
  the pivot rig by reproducing recorded global joint orientations (see
  the method notes in `bake_mocap.py`).

## Rebuilding

```
python3 tools/bake_mocap.py            # regenerates mocap_poses.json
tools/Godot_v4.7.2-stable_linux.x86_64 --headless --path godot \
  --script res://tools/generate_animations.gd   # rebuilds the library
```
