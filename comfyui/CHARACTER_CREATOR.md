# Chroma-only character creator

No PuLID, FLUX diffusion model or identity adapter. Uses standard ComfyUI nodes and your Chroma model, T5 encoder and compatible VAE.

1. Import chroma_character_creator.json. Select model files. Edit appearance prompt (defaults adult 30, 170 cm, medium build, modest muscle, T-shirt, trousers, shoes). Generate from empty 768 square latent and save directly to output/Chroma/character_base. The 1024 refinement branch is retained but muted by default because it degraded quality in local testing. Pose is prompt-guided, not guaranteed.
2. Import chroma_face_refinement.json. Load saved body image. In an image editor, align a face crop from your reference to the generated face on a full-size canvas matching the body dimensions. Load this aligned canvas as the second image. Paint the face region on the body image using ComfyUI Mask Editor. Queue. The reference is composited only within the mask, then Chroma refines that region at 0.35 denoise. Final composite preserves pixels outside the mask. Use a soft mask if available. Adjust denoise to balance likeness and blending. No calibrated 85% identity control; no automatic alignment. The face pass is manual and experimental.

No new custom nodes required. Graph links checked; local runtime and VRAM not tested. Height and build are prompt descriptions, not exact measurements. Existing chroma_tpose.json unchanged.
