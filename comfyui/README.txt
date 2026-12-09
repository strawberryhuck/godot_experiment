Chroma photographic T-pose workflow

Import chroma_tpose.json in ComfyUI Desktop. Select installed Chroma diffusion model, T5-XXL encoder and compatible VAE. Load a character reference and edit positive/negative prompts. Output: full-resolution photograph in output/Chroma/ plus preview. The square resize uses center crop to avoid stretching; use a square reference if cropping is undesirable. Pose is prompt-guided img2img, not guaranteed pose control.

custom_nodes/ contains the retained legacy sprite helper; it is not required by this workflow. If using that helper, remove the old nede_sprite installation before installing the renamed folder to avoid duplicate node registration. Local runtime testing remains necessary.
