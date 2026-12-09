# Nede artwork production pipeline

This folder contains authoring-time tooling only. Nothing here changes the Godot actor runtime or approved artwork under `art/`.

## Current contract (confirmed from `develop`)

- Eight rows: S, SW, W, NW, N, NE, E, SE.
- Eight frames per row, 96x128 pixels per frame, 768x1024 pixels per atlas.
- `actor_3d.gd` selects the highest-numbered valid `{animation}_vNNN.png` atlas. The current walk fallback is `art/walk_smooth_8.png`; other fallbacks are `*_v001.png`.
- Keep alpha, crisp pixel edges, consistent foot anchors and any approved outlines. New approved artwork gets incremented versions; never overwrite existing atlas files.

## First experiment

Start with *one* reference sprite and *one* externally supplied pose control image. The reference is the image-to-image starting latent; the pose is applied through a compatible SDXL ControlNet. This is a **baseline**, not a production guarantee of identity preservation. The ComfyUI canvas for experiments is 768x1024, which is **not** an individual output sprite cell. Do not directly copy experimental renders into `art/`.

A downloadable draft ComfyUI workflow is provided separately for local review. Its checkpoint and ControlNet filename fields must be selected from actual locally installed, compatible SDXL models before running. No checkpoints or custom nodes are bundled or committed.

## Local audit required

Confirm ComfyUI version, model family/filenames (especially whether Chroma or SDXL is installed), pose-ControlNet architecture and expected control image representation, and custom nodes. If no SDXL checkpoint or matching ControlNet exists, the SDXL baseline must be adapted before execution. No remote tool can introspect the local Windows ComfyUI installation.

## Validation status

Repository file paths and actor atlas logic: source audited. Binary PNG properties and ComfyUI runtime execution: **not yet tested**. This milestone creates only documentation; future workflow JSON and deterministic atlas tooling should be committed after local review.
