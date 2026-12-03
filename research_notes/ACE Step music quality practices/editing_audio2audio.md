# ACE-Step 1.5 Audio Editing and Audio-to-Audio (Repaint, Cover, Extend, Lego, Extract, Complete) in ComfyUI on 8 GB

Scope note: everything below is about ACE-Step **1.5** (released Jan/Feb 2026) unless explicitly labelled "v1". Research date: 2026-12-03. Official guidance and community anecdote are labelled separately.

## Q1. Which edit tasks does ACE-Step 1.5 officially support, and which model variants support each?

### Takeaway
ACE-Step 1.5 officially has six task types: text2music, cover (UI name "Remix"), repaint, lego, extract and complete. Cover and repaint run on turbo, SFT and base. Lego, extract and complete need a **base** checkpoint per the README, Gradio guide and Tutorial. "Extend" is not its own task: you extend a song by repainting past its end. For repaint quality, official and community sources lean toward SFT or base over turbo.

### Cited Findings
**Task list and model matrix (official)**
- The README's DiT table:
  - `acestep-v15-base`: Text2Music, Cover, Repaint and Extract/Lego/Complete; 50 steps; CFG.
  - `acestep-v15-sft`: Text2Music, Cover, Repaint; no Extract/Lego/Complete.
  - `acestep-v15-turbo`: Text2Music, Cover, Repaint; 8 steps; no CFG.
  - XL (4B) variants follow the same split. — [ACE-Step 1.5 README](https://github.com/ace-step/ACE-Step-1.5)
- The Tutorial lists the six `task_type` values: text2music, cover, repaint, lego, extract, complete. Lego, extract and complete are marked "Base model only". — [Tutorial.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/Tutorial.md)
- In the Gradio UI:
  - Turbo/SFT offer four modes: Simple, Custom, Remix (= cover) and Repaint.
  - Base models add Extract, Lego and Complete, for seven in total.
  - The model is chosen with "Main Model Path" in Service Configuration. — [GRADIO_GUIDE.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/GRADIO_GUIDE.md)
- **Conflict:** the official Musician's Guide says Lego, Extract and Complete "require a base or SFT model, not Turbo". The README, Tutorial and Gradio guide all say base only. — [ace_step_musicians_guide.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/ace_step_musicians_guide.md) vs [README](https://github.com/ace-step/ACE-Step-1.5). Treat base as the safe choice.

**What each task does (official)**
- **Repaint:**
  - Regenerates the beginning, a middle section, the ending or any region, using the surrounding source audio as context.
  - Operation range: 3 s to 90 s.
  - Uses: local changes, changing lyrics while keeping melody and orchestration, structural changes, continuing the start or end, and cloning timbre from context. — [Tutorial.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/Tutorial.md)
- **Extend:**
  - The Tutorial has no separate extend task. To continue a song you "Use Repaint at first audio's end to continue."
  - To join two clips, repaint the connection point. — [Tutorial.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/Tutorial.md)
  - The Gradio guide lists "extending songs" as a Repaint use case. — [GRADIO_GUIDE.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/GRADIO_GUIDE.md)
- **Cover:**
  - Keeps the source's melodic structure (melody, rhythm, chords, orchestration, some timbre) and changes style, details or lyrics.
  - `audio_cover_strength` runs 0.0–1.0, default 1.0; "higher = closer to reference". — [Tutorial.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/Tutorial.md)
- **Lego:** "Add new tracks to existing tracks (e.g., add drums to guitar)". It uses `repainting_start`/`repainting_end` to set where the new track goes. — [Tutorial.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/Tutorial.md)
- **Extract:** "Extract single tracks from mixed audio (e.g., separate vocals)". — [Tutorial.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/Tutorial.md)
- **Complete:** "Add mixed accompaniment to single track (e.g., add guitar+drums accompaniment to vocals)". — [Tutorial.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/Tutorial.md)

**Exact parameters and instruction strings (official INFERENCE.md and diffusers)**
- **Repaint:**
  - Parameters: `src_audio`, `repainting_start` (default 0.0), `repainting_end` (default -1 = end of file), `caption`, `chunk_mask_mode` (default "auto").
  - Use `chunk_mask_mode="explicit"` when the interval must be passed as the model's chunk mask; Gradio's Repaint selects this mode automatically.
  - The LM is skipped. — [INFERENCE.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/INFERENCE.md)
- **Cover:**
  - Parameters: `src_audio`, `caption`, `audio_cover_strength` (1.0 strong, 0.5 balanced, 0.1 loose), optional `lyrics`.
  - "Set smaller (0.2) for style transfer tasks."
  - The LM is skipped. — [INFERENCE.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/INFERENCE.md)
- **Lego:**
  - Parameters: `src_audio`, `instruction`, `caption`, `repainting_start`, `repainting_end`.
  - Example instruction: `"Generate the guitar track based on the audio context:"`.
  - Track names: vocals, backing_vocals, drums, bass, guitar, keyboard, percussion, strings, synth, fx, brass, woodwinds. — [INFERENCE.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/INFERENCE.md)
- **Extract:** instruction `"Extract the vocals track from the audio:"`. — [INFERENCE.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/INFERENCE.md)
- **Complete:** instruction `"Complete the input track with drums, bass, guitar:"`. — [INFERENCE.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/INFERENCE.md)
- **Default instruction:** text2music uses `"Fill the audio semantic mask based on the given conditions:"`.
- **Lego bug (PR #925):** lego was trained on `"Generate the {TRACK_NAME} track based on the audio context:"`, but before the fix inference fell back to the default text2music instruction, which caused noise output. Fixed in v0.1.5 (25 Mar 2026). — [PR #925](https://github.com/ace-step/ACE-Step-1.5/pull/925); [Releases](https://github.com/ace-step/ACE-Step-1.5/releases)
- **Diffusers `AceStepPipeline`:**
  - Exposes `task_type` (text2music/cover/repaint/extract/lego/complete), `track_name` (extract/lego), `complete_track_classes`, `src_audio`, `reference_audio` (timbre), `audio_codes` (forces cover), `repainting_start`/`repainting_end` (repaint and lego), `audio_cover_strength`, `instruction`, `cfg_interval_start/end`.
  - Its own repaint example uses `prompt="Epic rock guitar solo", task_type="repaint", repainting_start=10.0, repainting_end=20.0`. — [Diffusers AceStep docs](https://huggingface.co/docs/diffusers/v0.39.0/api/pipelines/ace_step)
- Reference audio is cropped or repeated to 30 s (three 10 s segments from the front, middle and back) before the timbre encoder. — [Diffusers AceStep docs](https://huggingface.co/docs/diffusers/v0.39.0/api/pipelines/ace_step)

**Mechanism (technical report)**
- The "Masked Generative Framework" supports six modes by changing the Source Latent and the Mask: Text-to-Music, Cover, Repainting, Track Extraction, Layering, Completion.
- The DiT input is Source + Noised Target + Mask, combined and patchified.
- Cover keeps the melodic skeleton through FSQ-tokenized 5 Hz codes used as the source latent, while timbre is re-synthesized.
- 6M stem-separated tracks were added in "Omni-Task Fine-tuning" for extraction and repainting. — [arXiv 2602.00744v3](https://arxiv.org/html/2602.00744v3)
- The report gives no exact instruction strings and no turbo-vs-base comparison for editing tasks. — [arXiv 2602.00744v3](https://arxiv.org/html/2602.00744v3)

**Recommended step and CFG settings (official)**
- Turbo: 8 steps (range 1–20), guidance auto-corrected to 1.0, `shift=3.0`.
- Base: 1–200 steps, 32–64 recommended; `guidance_scale` typically 5.0–9.0. — [INFERENCE.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/INFERENCE.md)
- The Gradio base/SFT default guidance is 7.0, and base-only controls include Use ADG and CFG Interval Start/End. — [GRADIO_GUIDE.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/GRADIO_GUIDE.md)
- Diffusers says users commonly raise steps to 30–60 on base/SFT; base/SFT use APG rather than vanilla CFG. — [Diffusers AceStep docs](https://huggingface.co/docs/diffusers/v0.39.0/api/pipelines/ace_step)

**Model choice for repaint**
- Official (acestep.vst3 / acestep.cpp project): repaint "requires the SFT model", because "the turbo model is less performant for this task".
  - Its example: caption "Smooth jazz guitar solo with reverb", region 10–25 s, 50 steps, guidance 1.0, shift 1.0. — [acestep.vst3](https://github.com/ace-step/acestep.vst3)
- Community anecdote: one user reported that the base model "also works for repainting" and sounded better than turbo. — [Issue #1231](https://github.com/ace-step/ACE-Step-1.5/issues/1231)

### Inferences
- For this project's 2B-only rule, the edit-capable checkpoints are 2B turbo, 2B SFT and 2B base. Only **2B base** covers every task, including lego, so it is the one extra checkpoint worth adding for editing.
- Extend is just repaint with a window past the end, so any tool that exposes repaint (or the RyanOnTheInside Edit Guider's extend fields) covers it.

### Gaps
- No official per-task step/CFG recommendations for repaint or lego beyond the general turbo/base defaults.
- The official docs do not say whether lego returns **only the new stem** or a new mix. PR #925 and the Tutorial are silent. The training description (stem-separated data, "Generate the guitar track") suggests stem-only output, but this is unverified: test it.
- The Musician's Guide vs README conflict on SFT support for lego/extract/complete is unresolved.

---

## Q2. Can these be done with native ComfyUI nodes (VAEEncodeAudio -> KSampler denoise < 1, masks, reference audio with generate_audio_codes off)?

### Takeaway
Only partly. Current ComfyUI master has five ACE nodes:
- `TextEncodeAceStepAudio`, `TextEncodeAceStepAudio1.5`, `EmptyAceStepLatentAudio` and `EmptyAceStep1.5LatentAudio`.
- An **experimental `ReferenceTimbreAudio` ("Set Reference Audio")** node. It gives a native **cover-like** mode, with structure from the reference's semantic codes plus its timbre, but **no cover-strength control**.

There is **no native repaint, lego, extract or complete**. The ACE-Step 1.5 model wrapper hard-codes the chunk mask to all ones. Generic SDEdit (VAEEncodeAudio -> KSampler with denoise < 1) and `SetLatentNoiseMask` are the only native "edit" levers, and neither is documented for ACE 1.5.

### Cited Findings
- **Comfy docs status:**
  - The native ACE-Step 1.5 templates are text-to-music only: AIO `audio_ace_step_1_5_checkpoint.json` and split `audio_ace_step_1_5_split.json`.
  - The docs list Cover and Repaint as "Coming Soon". — [docs.comfy.org ACE-Step 1.5](https://docs.comfy.org/tutorials/audio/ace-step/ace-step-v1-5)
  - The launch blog said "Cover, Repaint, and other features aren't yet supported in ComfyUI". — [Comfy blog](https://blog.comfy.org/p/ace-step-15-is-now-available-in-comfyui)
- **Node inventory** in `comfy_extras/nodes_ace.py` (master): `TextEncodeAceStepAudio`, `TextEncodeAceStepAudio1.5`, `EmptyAceStepLatentAudio`, `EmptyAceStep1.5LatentAudio`, plus `ReferenceTimbreAudio` (display name "Set Reference Audio", category model/conditioning, experimental). — [nodes_ace.py](https://raw.githubusercontent.com/comfyanonymous/ComfyUI/master/comfy_extras/nodes_ace.py)
- **`TextEncodeAceStepAudio1.5` inputs:**
  - clip, tags, lyrics, seed, bpm (10–300), duration, timesignature (2/3/4/6), language, keyscale.
  - `generate_audio_codes` (default True, advanced), whose tooltip says "Turn this off if you are giving the model an audio reference".
  - cfg_scale 2.0, temperature 0.85, top_p 0.9, top_k 0, min_p 0. — [nodes_ace.py](https://raw.githubusercontent.com/comfyanonymous/ComfyUI/master/comfy_extras/nodes_ace.py)
- **`ReferenceTimbreAudio`:** takes a conditioning and an optional LATENT, and appends the latent under `reference_audio_timbre_latents`. — [nodes_ace.py](https://raw.githubusercontent.com/comfyanonymous/ComfyUI/master/comfy_extras/nodes_ace.py)
- **`ACEStep15.extra_conds` in `comfy/model_base.py`:**
  - With no reference, `refer_audio` falls back to a silence latent.
  - With a reference, the last reference latent is cropped to the noise length and `is_covers` is set True.
  - With no reference and no audio codes, `is_covers` is False. — [model_base.py](https://raw.githubusercontent.com/comfyanonymous/ComfyUI/master/comfy/model_base.py)
- **In `comfy/ldm/ace/ace_step15.py` forward():**
  - The source latents are the LM hints. Hints come from `audio_codes` if given, otherwise from tokenizing `refer_audio`.
  - `chunk_masks = torch.ones_like(x)` is hard-coded, and `context_latents = torch.cat([src_latents, chunk_masks], dim=-1)`.
  - `src_latents` and `chunk_masks` are not accepted from conditioning. — [ace_step15.py](https://raw.githubusercontent.com/comfyanonymous/ComfyUI/master/comfy/ldm/ace/ace_step15.py)
- **v1 (not 1.5):** ComfyUI's ACE-Step **v1** docs have an audio-to-audio workflow (`ace_step_1_m2m_editing.json`).
  - It uses the KSampler `denoise` setting: "smaller values result in more similarity to the original audio"; 1.0 is roughly no audio input.
  - Edits are made by changing tags (e.g. male voice to female voice) and lyrics: "Providing lyrics is very important for audio editing".
  - No numeric range is recommended. — [docs.comfy.org ACE-Step v1](https://docs.comfy.org/tutorials/audio/ace-step/ace-step-v1)
- **Community:** RyanOnTheInside publishes an ACE-Step 1.5 "Latent Noise Mask" workflow (`examples/ace1.5/latent_noise_mask.json`) for repainting a time region. The page does not confirm whether it uses the stock `SetLatentNoiseMask` or the author's own mask nodes. — [CivitAI ACEStep Tooling: Latent Noise Mask](https://civitai.com/models/1558969/acestep-tooling?modelVersionId=2689438); [examples/ace1.5 folder](https://github.com/ryanontheinside/ComfyUI_RyanOnTheInside/tree/main/examples/ace1.5)

### Inferences
- **Native cover-like graph (untested):**
  - Chain: LoadAudio -> VAEEncodeAudio (ACE 1.5 VAE) -> LATENT -> `ReferenceTimbreAudio.latent`.
  - Positive conditioning comes from `TextEncodeAceStepAudio1.5`, with `generate_audio_codes=false`, the new style caption and the same lyrics/BPM/key, passed through `ReferenceTimbreAudio`.
  - Then EmptyAceStep1.5LatentAudio (same seconds as the source) -> ModelSamplingAuraFlow (shift 3) -> KSampler (turbo: 8 steps, cfg 1) -> VAEDecodeAudio.
  - Per the code, this is roughly cover at strength 1.0 with timbre taken from the same song. It re-renders the **whole** mix, so it cannot keep a loved vocal take untouched.
  - The user's ComfyUI 0.47 must show `ReferenceTimbreAudio` in `/object_info` before any graph is built. Project rule: never guess node classes.
- **Native SDEdit (untested starting point):**
  - Chain: VAEEncodeAudio -> KSampler (denoise ~0.3–0.6) re-renders the whole song with drift. Lower denoise means closer to the source, per the v1 docs' semantics.
  - It cannot keep the vocal bit-exact and has no notion of a time window. It is not a good fit for any of the user's three needs.
- **Native `SetLatentNoiseMask`:**
  - In principle this gives RePaint-style per-step blending with a time mask on the 25 Hz latent. Frame = seconds × 25, from the latent length formula `round(seconds*48000/1920)`.
  - It bypasses ACE 1.5's trained chunk-mask conditioning, so the model "sees" no explicit repaint context. Seams are likely worse than a real repaint task. Treat it as experimental.
- **Bottom line:** for real repaint, extend or lego inside ComfyUI, a custom node pack is required (Q3).

### Gaps
- Could not confirm which ComfyUI version first shipped `ReferenceTimbreAudio`, so it is unknown whether 0.47 has it. Check `http://127.0.0.1:8188/object_info/ReferenceTimbreAudio`.
- No source gives recommended KSampler denoise values for ACE-Step **1.5** audio-to-audio.
- No source confirms that stock `SetLatentNoiseMask` works correctly on ACE 1.5's `[B,64,T]` audio latents.

---

## Q3. Which custom node packs add ACE-Step 1.5 task support to ComfyUI, and how to run the official app on 8 GB?

### Takeaway
The best fit for this setup is **ComfyUI_RyanOnTheInside**. It adds native-model "guider" nodes for Edit (extend/repaint), Cover, Extract and Lego that plug into `SamplerCustomAdvanced`, and it uses ComfyUI's own model loading, so VRAM use matches native.

The other two packs:
- The **official org pack (ACE-Step-ComfyUI)** is an API client that needs a separate ACE-Step 1.5 server, which is a VRAM fight on 8 GB.
- **ComfyUI-AceMusic** claims full support but its install points at the v1 package. Treat it with caution.

The official Gradio app runs on 8 GB with automatic INT8 and CPU offload, and it is the most reliable way to get every task, lego included, with the base model.

### Cited Findings
**ComfyUI_RyanOnTheInside** (ryanontheinside; install via ComfyUI Manager; repo https://github.com/ryanontheinside/ComfyUI_RyanOnTheInside)
- **Nodes:**
  - "ACE-Step 1.5 Edit Guider (Extend/Repaint)", "Cover Guider", "Extract Guider", "Lego Guider", "Semantic Extractor".
  - Experimental EQ/trajectory nodes. — [comfy.icu Lego Guider](https://comfy.icu/node/ACEStep15NativeLegoGuider)
- **Edit Guider:**
  - Inputs: model, positive, negative, `source_latents`, `cfg` (default 1.0), `extend_left_seconds`/`extend_right_seconds` (0–240), `repaint_start_seconds`/`repaint_end_seconds` (default -1 = off; absolute seconds), optional `reference_latent` (timbre only).
  - Outputs: GUIDER and output_latent.
  - Setting extend > 0 gives extend; setting both repaint fields gives repaint.
  - The first run auto-downloads "silence latents" from Hugging Face. — [comfy.icu Edit Guider](https://comfy.icu/node/ACEStep15NativeEditGuider)
- **Lego Guider:**
  - Inputs: model, positive, negative, `cfg` (base default 7.0; "Turbo uses 1.0"), `source_latents`, `track_name` (vocals, drums, bass, guitar, keyboard, strings, percussion, synth, fx, brass, woodwinds, backing_vocals), `start_seconds`, `end_seconds`, optional `reference_latent` (sets timbre).
  - Output: GUIDER, used with SamplerCustomAdvanced. — [comfy.icu Lego Guider](https://comfy.icu/node/ACEStep15NativeLegoGuider)
- **Example workflows** in `examples/ace1.5`: `audio_ace_step_1_5_edit.json`, `audio_ace_step_1_5_edit_with_reference.json`, `audio_ace_step_1_5_cover.json`, `audio_ace_step_1_5_cover_semantic_blending.json`, `latent_noise_mask.json`, `advanced_remixing.json`, plus others. — [GitHub examples/ace1.5](https://github.com/ryanontheinside/ComfyUI_RyanOnTheInside/tree/main/examples/ace1.5)
  - The top-level `acestep_repaint.json` and `acestep_extend.json` appear to be ACE **v1**-era files. — [GitHub examples](https://github.com/ryanontheinside/ComfyUI_RyanOnTheInside/tree/main/examples)
- **Status:**
  - The author's announcement said Edit and Cover work and that Extract and Lego were "work in progress", to be finished depending on community interest. — [r/StableDiffusion post mirror](https://t.me/s/rStableDiffusion/59993)
  - The later comfy.icu listing shows a fully specified Lego Guider, so lego appears to have shipped since, but no release note was found.
  - No VRAM figures were published.

**ACE-Step-ComfyUI** (official ace-step org; https://github.com/ace-step/ACE-Step-ComfyUI)
- **Nodes:** Text2music Gen Params, Settings, Text2music Server, Audio Codes, Show Text.
- **Tasks:**
  - Cover/remix triggers automatically when `src_audio`/`audio_codes` is connected, with `cover_strength` and `remix_strength` controls.
  - Repaint uses `is_repaint` plus `repaint_start`/`repaint_end`.
  - `refer_audio` is supported. No lego, extract or complete.
- **Local mode:** clone ACE-Step-1.5, `uv sync`, run `acestep-openrouter --host 0.0.0.0 --port 8002`. Cloud mode uses acemusic.ai.
- **Install:** ComfyUI Manager or a git clone plus requirements. — [ACE-Step-ComfyUI](https://github.com/ace-step/ACE-Step-ComfyUI)

**ComfyUI-AceMusic** (hiroki-abe-58; https://github.com/hiroki-abe-58/ComfyUI-AceMusic)
- **Nodes:** 15, including Cover, Repaint, Retake, Extend and Edit. No lego, extract or complete.
- **VRAM:** "8GB+" in normal mode, about 4 GB with `cpu_offload`.
- **Install:** the Manual steps include `pip install git+https://github.com/ace-step/ACE-Step.git`. That is the **v1** repo URL, which conflicts with the "ACE-Step 1.5" claim. The source is self-reported (dev.to, Feb 2026). — [dev.to write-up](https://dev.to/genelab_999/comfyui-acemusic-the-first-full-implementation-of-ace-step-15-features-that-werent-yet-2kje)

**Model files in ComfyUI format**
- `Comfy-Org/ace_step_1.5_ComfyUI_files/split_files/diffusion_models` contains:
  - `acestep_v1.5_base.safetensors` (4.79 GB) and `acestep_v1.5_turbo.safetensors` (4.79 GB).
  - XL base/sft/turbo bf16 (9.97 GB each, off-limits here).
  - **No 2B SFT file.** — [HF Comfy-Org files](https://huggingface.co/Comfy-Org/ace_step_1.5_ComfyUI_files/tree/main/split_files/diffusion_models)
- The split workflow also uses `qwen_0.6b_ace15.safetensors` / `qwen_1.7b_ace15.safetensors` (text encoders) and `ace_1.5_vae.safetensors`. — [docs.comfy.org ACE-Step 1.5](https://docs.comfy.org/tutorials/audio/ace-step/ace-step-v1-5)

**Official app on 8 GB**
- **Install and launch:**
  - `uv sync`, then `uv run acestep` (Gradio at :7860) or `uv run acestep-api` (REST at :8001). Python 3.11–3.12.
  - Windows portable packages exist, plus `start_gradio_ui.bat`.
  - Settings persist in `.env`. — [README](https://github.com/ace-step/ACE-Step-1.5)
- **8 GB tier (GPU_COMPATIBILITY.md, Tier 4, 8–12 GB):**
  - XL not supported; the 2B DiT is about 4.7 GB of weights.
  - 0.6B LM only; offload CPU + DiT; INT8 on by default.
  - Max duration 8 min with LM, 10 min without; max batch 2 with LM, 4 without. — [GPU_COMPATIBILITY.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/GPU_COMPATIBILITY.md)
- **Gradio automatic settings:** Offload to CPU and INT8 turn on below 20 GB; Offload DiT to CPU turns on below 12 GB. LoRA cannot load on INT8-quantized models. — [GRADIO_GUIDE.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/GRADIO_GUIDE.md)
- **Python API:** `offload_to_cpu=True` and `quantization="int8_weight_only"` are recommended below 20 GB. There is also an automatic VRAM guard and adaptive VAE decode with CPU fallback. — [INFERENCE.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/INFERENCE.md)
- **acestep.vst3 / acestep.cpp (GGUF, C++):**
  - Supports repaint (SFT), cover and lego (base).
  - Its own VRAM figures are about 7 GB for the LM pipeline and about 12 GB for the synth pipeline. — [acestep.vst3](https://github.com/ace-step/acestep.vst3)
- **Relevant fixes in release notes:**
  - v0.1.5: lego instruction fix (#925).
  - v0.1.7: duration auto-locked to `src_audio` for cover/repaint/lego/extract (#1031, #1033).
  - v0.1.8: repaint source-latent caching, an MLX boundary-blend fix, and an extract/lego temp-dir fix. — [Releases](https://github.com/ace-step/ACE-Step-1.5/releases)

### Inferences
- **For this repo (8 GB, ComfyUI already loaded with Graph A/B):**
  - The lowest-friction path is the RyanOnTheInside pack plus `acestep_v1.5_base.safetensors` (and the existing turbo) in `models/diffusion_models`.
  - It reuses ComfyUI's loaders and VAE, so no second Python environment or server is needed. This fits the project rule of keeping each graph small.
- **The official-org pack and the Gradio app:** both mean a second Python environment (uv) holding its own model copy, plus VRAM contention with ComfyUI. Run them only with ComfyUI idle or stopped.
- **No 2B SFT in the Comfy-Org repack:** "repaint with SFT" inside ComfyUI means 2B **base** (CFG, 32–64 steps) or turbo. SFT is available in the official app.
- **Under the project's 8 GB rule:** a single repaint or lego pass on the 2B base (about 4.8 GB bf16) should fit with ComfyUI's smart offload. Keep it as its own small graph (e.g. a `Workflows\03_edit_acestep_api.json`), never merged into Graph B.

### Gaps
- No maintainer-stated VRAM numbers for the RyanOnTheInside guiders.
- No changelog confirming that Lego and Extract are finished.
- Could not view the ace1.5 example JSONs' node graphs, so exact node IDs and widget orders must come from `/object_info` after install, per project rules.
- ComfyUI-AceMusic's real backend (v1 vs 1.5) is unverified.

---

## Q4. How to add a lead guitar solo or fills into existing gaps so it matches the song's chords?

### Takeaway
There are two model-native routes, and both condition the new guitar on the existing audio. That is exactly what separate generation lacked.

- **(a) Repaint** the instrumental gap on the full mix with a guitar-solo caption. Works on any variant (SFT or base preferred). Everything outside the window is kept.
- **(b) Lego** with the 2B **base** model: `track_name=guitar` and the window set to the gap. It generates a guitar part "based on the audio context".

If both disappoint, a MIDI route (chord detection, then a guitar instrument in the DAW) gives full control.

### Cited Findings
- **Repaint keeps the context:**
  - Repaint uses "surrounding source audio as context" and handles rhythm, harmony and timbre continuity.
  - It allows lyric or structure changes while keeping melody and orchestration.
  - Range 3–90 s. — [Tutorial.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/Tutorial.md)
- **Official repaint examples are guitar solos:**
  - Diffusers: "Epic rock guitar solo", 10–20 s. — [Diffusers AceStep docs](https://huggingface.co/docs/diffusers/v0.39.0/api/pipelines/ace_step)
  - acestep.vst3: "Smooth jazz guitar solo with reverb", 10–25 s, SFT, 50 steps. — [acestep.vst3](https://github.com/ace-step/acestep.vst3)
- **Lego definition and track name:**
  - Lego adds tracks "coordinated in rhythm and harmony" with the existing audio, using `repainting_start`/`repainting_end` for the new track's area. — [Tutorial.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/Tutorial.md)
  - Track name `guitar`; instruction `"Generate the guitar track based on the audio context:"`. — [INFERENCE.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/INFERENCE.md)
  - acestep.vst3's lego example: caption "electric guitar riff, funk guitar, house music, instrumental" with `"lego": "guitar"` on `acestep-v15-base`. — [acestep.vst3](https://github.com/ace-step/acestep.vst3)
- **Lego in ComfyUI:**
  - The RyanOnTheInside Lego Guider exposes `track_name`, `start_seconds`, `end_seconds` and optional `reference_latent` to set the timbre of the generated track.
  - CFG is 7 on base. — [comfy.icu Lego Guider](https://comfy.icu/node/ACEStep15NativeLegoGuider)
- **Musician's Guide:** describes lego as "Add layers to a backing track", and `[Instrumental]` as the structure tag for a vocal-free section. — [Musician's guide](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/ace_step_musicians_guide.md)
- **Complete (base):** generates backing for a partial track, e.g. "Complete the input track with drums, bass, guitar:". This is for adding a full band to a solo stem, not for solos in gaps. — [INFERENCE.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/INFERENCE.md)

### Inferences
**Recommended order for "keep this vocal take, add a cutting rock lead in gaps X–Y":**

1. **Repaint each gap on the full mix.**
   - Set `repainting_start`/`end` to the gap only, starting just after the last vocal syllable and ending just before the next. Snap to bar lines at the locked BPM; one bar = 60/BPM × 4 s in 4/4.
   - Keep the window at least 3 s, per the official range.
   - Caption: the song's normal caption plus "cutting overdriven rock lead guitar solo, bluesy bends". Lyrics: `[Instrumental]` or `[Guitar Solo]`. Keep BPM and key identical to the original draft.
   - The vocal outside the window is preserved, and the chords inside should follow the surrounding harmony because the model sees the context.
   - Generate 2–4 seeds per gap; the Musician's Guide says to almost never generate just one.
2. **If the repaint rewrites the drums or bass too much in the gap, use lego** (2B base; window = gap; track guitar; caption describing the lead tone).
   - Lego output likely needs to be summed with the original in MorningDAW, so check whether it returns a stem or a mix.
   - Optionally feed a short reference clip of the desired guitar tone as `reference_latent`.
3. **MIDI fallback:** run MorningDAW's `detect_chords` on the mix, then `write_melody`/`chords_to_notes` to sketch a lead line on the chord track, then play it through a guitar VST (see `Docs/MORNINGDAW_FREE_INSTRUMENTS.md`). Chord matching is guaranteed, but realism depends on the instrument.

- Repaint operates on the mix. If the user wants the guitar as a separate stem for mixing, run Graph B (RoFormer/Demucs) on the repainted song afterward. Alternatively, repaint the instrumental-only stem, but then the vocal is no longer in the context. This is untested; the model was trained on full mixes plus stems.

### Gaps
- No community reports found (Reddit or GitHub) specifically on lego guitar quality or on repaint-to-solo results. Reddit searches returned nothing relevant.
- Unknown whether lego with a window leaves the rest of the timeline silent (stem) or returns the full mix.

---

## Q5. Can you change only the vocal (timbre or voice) while keeping the backing?

### Takeaway
Not cleanly with ACE-Step 1.5. Repaint and cover regenerate the **whole mix** inside their window or song, and timbre-reference conditioning steers the whole render, not one stem. Lyric changes in a line are a repaint job, where the backing is regenerated in that window and kept outside it. Changing the singer's voice while keeping everything else is still a voice-conversion (RVC) job on the separated vocal stem, which is this project's existing Graph B route.

### Cited Findings
- Repaint supports "lyric changes while keeping melody and orchestration" within the window and "cloning timbre from context". — [Tutorial.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/Tutorial.md)
- Cover keeps melody, rhythm, chords and orchestration and changes style, details or lyrics. It re-synthesizes timbre while the 5 Hz semantic codes hold the skeleton. — [Tutorial.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/Tutorial.md); [arXiv 2602.00744v3](https://arxiv.org/html/2602.00744v3)
- The `reference_audio` timbre input is a global timbre/style reference for cover and style transfer. — [Tutorial.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/Tutorial.md); [Diffusers AceStep docs](https://huggingface.co/docs/diffusers/v0.39.0/api/pipelines/ace_step)
- The report trained timbre reference on voice-masked stems cut into 30 s windows for "zero-shot timbre cloning". — [arXiv 2602.00744v3](https://arxiv.org/html/2602.00744v3)
- The Musician's Guide has no dedicated voice-change tool; vocal character comes from the caption (e.g. male or female vocal style). — [Musician's guide](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/ace_step_musicians_guide.md)
- v1-era ComfyUI docs show vocal changes by swapping tags ("male voice" to "female voice") in audio-to-audio. That regenerates the whole track with denoise drift. — [docs.comfy.org ACE-Step v1](https://docs.comfy.org/tutorials/audio/ace-step/ace-step-v1)
- Extract (base) can isolate a vocals track: `"Extract the vocals track from the audio:"`. — [INFERENCE.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/INFERENCE.md)

### Inferences
- **To fix one sung line** (wrong word, bad phrasing): repaint a window of at least 3 s around the line with corrected lyrics. The backing in that window is regenerated but should stay close because of the context. Inferred from the Tutorial's lyric-change use case.
- **To change who sings** (timbre) while keeping the take's performance and backing: separate with RoFormer, run RVC on `02_vocals_orig`, then remix. This matches the project's planned custom-voice route and does not touch the backing.
- **Duets:** the project rule against RVC on duet stems still applies. A repaint of a single line is the only ACE-native fix there.

### Gaps
- No official or community source shows a "vocal-only" repaint that leaves the instrumental bit-identical inside the window.

---

## Q6. Practical results: seams at repaint boundaries, quality loss, window width, crossfades, and making a song end shortly after the last lyric

### Takeaway
Official guidance is thin:
- Repaint range is 3–90 s.
- Use seconds, not mm:ss.
- Use repaint at a clip's end to continue, or at a join to blend.

The one well-documented artifact is a **loudness jump**. The official pipeline peak-normalizes the whole spliced song, so untouched audio gets quieter next to a louder repainted section. The issue is open and unfixed; work around it by splicing and gain-matching in the DAW. For endings, repaint cannot shorten a file, because duration is locked to `src_audio`. Repaint the tail into an ending, then trim and fade.

### Cited Findings
- **Window range:** 3 s to 90 s. — [Tutorial.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/Tutorial.md)
- **Join and continuation advice:** "Use Repaint at first audio's end to continue, making transitions naturally connect". Repaint the join between two clips. — [Tutorial.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/Tutorial.md)
- **Loudness jump (issue #1374):**
  - Reported 2026-11-09, still open, marked stale 2026-12-01, no maintainer reply.
  - Repaint output is peak-normalized as a whole after splicing. A louder replacement lowers the untouched audio and causes "a loudness jump at the edit".
  - The reporter's unmerged patch RMS-matches the replacement to the original section, skips whole-track normalization and whole-song fades for repaint, and crossfades at the edit boundaries. No crossfade length is given. — [Issue #1374](https://github.com/ace-step/ACE-Step-1.5/issues/1374)
- **Seconds only:** a "no change" repaint was caused by typing times as minutes,seconds. Repaint fields must be plain seconds. — [Issue #1231](https://github.com/ace-step/ACE-Step-1.5/issues/1231)
- **Chunk-mask mode:** an issue reported that the Gradio Repaint did not pass the explicit chunk-mask mode. INFERENCE.md now says Gradio selects `chunk_mask_mode="explicit"` automatically. — [Issue #1291 title via search](https://github.com/ace-step/ACE-Step-1.5/issues/1291); [INFERENCE.md](https://raw.githubusercontent.com/ace-step/ACE-Step-1.5/main/docs/en/INFERENCE.md)
- **Boundary blend:** a fix for repaint step-injection and boundary blend on Mac/MLX landed in v0.1.8. The official pipeline therefore does some boundary blending, but the parameters are not documented. — [Releases](https://github.com/ace-step/ACE-Step-1.5/releases)
- **Duration lock:** cover, repaint, lego and extract duration is auto-locked to `src_audio` (#1031, #1033). — [Releases](https://github.com/ace-step/ACE-Step-1.5/releases)
- **Quality anecdote:** base-model repaint sounded better than turbo (one user). — [Issue #1231](https://github.com/ace-step/ACE-Step-1.5/issues/1231)
- **Official repaint model note:** "the turbo model is less performant for this task". — [acestep.vst3](https://github.com/ace-step/acestep.vst3)
- **Outro tag:** the Musician's Guide says `[Outro]` "Winds down, often fades". — [Musician's guide](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/ace_step_musicians_guide.md)
- **Takes:** generate 2–4 variations; "you should almost never generate just one version". — [Musician's guide](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/ace_step_musicians_guide.md)

### Inferences
**Seam-safe repaint procedure (practical, not official):**
1. Snap window edges to bar lines at the song's locked BPM. Start slightly *after* the last thing you want to keep, and keep the window at least 3 s.
2. Repaint at 2–4 seeds.
3. Don't rely on the tool's full-file output if it normalized. Import the original and the repaint into MorningDAW on two tracks. Duration is locked, so they align sample-for-sample.
4. Gain-match the repainted region to the original by RMS (the fix proposed in #1374).
5. Crossfade the original into the repaint inside the window edges, 20–100 ms equal-power at each boundary. Common DAW comping practice; no ACE source gives a length.

The RyanOnTheInside Edit Guider works at the latent level and returns a full latent. Whether its output is normalized depends on the downstream VAEDecodeAudio/Save nodes, not the ACE pipeline's normalizer. The #1374 bug is in the official `inference.py`.

**"End shortly after the last lyric" (three options):**
- **(i) Plain edit (cheapest):** trim a bar or two after the last lyric and apply a fade. The untracked `Scripts/Set-SongEnd.ps1` in this repo appears to be for this.
- **(ii) Musical ending via repaint:**
  - Window from roughly 1 bar after the last sung word to `-1` (end of file).
  - Caption: "song ends, final chord rings out, then silence". Lyrics: `[Outro]`.
  - Then trim the trailing silence. Duration is locked, so repaint cannot make the file shorter by itself.
- **(iii) Prevent it at draft time:** set Graph A's duration to roughly the lyric length plus a short outro, and put `[Outro]` at the end of the lyrics.

### Gaps
- No Reddit or forum reports were found on seam audibility, how much wider than the target region a repaint window should be, or crossfade lengths. Searches on Reddit and GitHub returned none.
- No official numbers for repaint's internal boundary-blend width.
- No measured quality-loss data (e.g. repeated repaint passes or VAE round-trips) for ACE 1.5.
