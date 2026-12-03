# ACE-Step 1.5: Model Variants, Sampler/LM Settings and Seed Strategy for an 8 GB GPU in ComfyUI

Scope note: everything below is ACE-Step **1.5** (released 2026-01-28; XL released 2026-04-02) unless explicitly labelled "v1 (3.5B)". Sources marked **[Official]** are the ACE-Step repo/docs/model cards/arXiv report or Comfy-Org code/docs/blog. Sources marked **[Community]** are third-party blogs, forum posts or issue comments.

User baseline being evaluated: ComfyUI 0.47 native nodes, `ace_step_1.5_turbo_aio.safetensors` via CheckpointLoaderSimple, ModelSamplingAuraFlow shift 3.0, TextEncodeAceStepAudio1.5 (generate_audio_codes=true, cfg_scale 2.0, temperature 0.85, top_p 0.9, top_k 0, min_p 0), EmptyAceStep1.5LatentAudio, KSampler 8 steps / cfg 1.0 / euler / simple / denoise 1.0, VAEDecodeAudio.

## 1. Which checkpoints and LM sizes exist, what fits in 8 GB, AIO vs split, quantized versions

### Takeaway
There are six DiT checkpoints (2B: turbo, sft, base; 4B XL: xl-turbo, xl-sft, xl-base) plus experimental 2B turbo shift variants, and three 5Hz LMs (0.6B, 1.7B, 4B). On 8 GB, the official guidance is the 2B turbo DiT with the 0.6B LM (1.7B is the default on 8-16 GB in the tutorial, but the GPU-compatibility tier for 8 GB allows only 0.6B); all XL models and the 4B LM are out of budget. The user's AIO file is the official Comfy-Org "recommended for most users" choice and appears to bundle turbo DiT + 1.7B LM + 0.6B text encoder + VAE; split files are not higher quality, they only allow swapping the LM size or DiT variant. There is no official fp8 ComfyUI file; GGUF builds exist but target acestep.cpp, not ComfyUI.

### Cited Findings
**DiT variants (official)**
- Official model-zoo table: `acestep-v15-base` 50 steps, CFG yes, quality Medium / diversity High / fine-tunability Easy, supports extract, lego, complete; `acestep-v15-sft` 50 steps, CFG yes, quality High / diversity Medium; `acestep-v15-turbo` 8 steps, no CFG, quality Very High / diversity Medium / fine-tunability Medium. **[Official]** — [ACE-Step 1.5 GitHub README](https://github.com/ace-step/ACE-Step-1.5)
- XL (4B DiT) family: `acestep-v15-xl-base` (50 steps, CFG, quality High), `acestep-v15-xl-sft` (50 steps, CFG, quality Very High), `acestep-v15-xl-turbo` (8 steps, no CFG, quality Very High); released 2026-04-02. **[Official]** — [ACE-Step 1.5 GitHub README](https://github.com/ace-step/ACE-Step-1.5); [HF xl-turbo card](https://huggingface.co/ACE-Step/acestep-v15-xl-turbo); [HF xl-base card](https://huggingface.co/ACE-Step/acestep-v15-xl-base)
- XL weights are "~9GB bf16" vs "~4.7GB" for 2B; XL needs "≥12GB VRAM (with offload + quantization) or ≥20GB (without offload)". **OUT OF BUDGET for this project (8 GB rule).** **[Official]** — [ACE-Step 1.5 GitHub README](https://github.com/ace-step/ACE-Step-1.5); [HF xl-base card](https://huggingface.co/ACE-Step/acestep-v15-xl-base)
- The official GPU compatibility table marks XL (4B) DiT as not supported (❌) on the 8-12 GB tier. **[Official]** — [GPU_COMPATIBILITY.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/GPU_COMPATIBILITY.md)
- Comfy blog: XL-SFT is described as "peak audio quality" with some loss in diversity; XL-base as most versatile/highest diversity; xl-turbo 8 steps, ~6x faster, no CFG. A blog commenter said XL-base vocals sounded like "in a tin shower" vs Suno **[Community comment]**. — [Comfy blog: ACE-Step 1.5 XL](https://blog.comfy.org/p/ace-step-15-xl-commercial-grade-music)
- Turbo shift variants: `acestep-v15-turbo-shift1`, `acestep-v15-turbo-shift3`, and an experimental `acestep-v15-turbo-continuous` (shift range 1-5) are referenced; the official repo config examples use `acestep-v15-turbo-shift3` as a valid model name. The continuous-variant description comes from a fork's PyPI page (verify on the official HF org). — [PyPI ace-step15-fork README](https://pypi.org/project/ace-step15-fork/) **[Community mirror of official README]**
- Official tutorial on the shift variants: `turbo-shift1` gives richer details with weaker semantics; `turbo-shift3` gives clearer timbre but "may sound dry". **[Official]** — [ACE-Step Tutorial.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- Technical report: the distilled (turbo) model was trained with shift sampled from {1, 2, 3}; "The distilled model reduces inference from 50 to 8 steps (Shift=3) without Classifier-Free Guidance"; distillation is Decoupled DMD2 + GAN discriminator. **[Official]** — [arXiv 2602.00744](https://arxiv.org/html/2602.00744)
- The report says DiT is ~2B params with hybrid attention (sliding-window odd layers, global GQA even layers); caption embeddings come from Qwen3-0.6B. **[Official]** — [arXiv 2602.00744](https://arxiv.org/html/2602.00744)

**LM ("5Hz LM") sizes (official)**
- `acestep-5Hz-lm-0.6B` (Qwen3-0.6B base): audio understanding Medium, composition Medium, copy melody Weak; `acestep-5Hz-lm-1.7B` (Qwen3-1.7B): Medium/Medium/Medium; `acestep-5Hz-lm-4B` (Qwen3-4B): Strong/Strong/Strong. All are compatible with XL DiTs. **[Official]** — [ACE-Step 1.5 GitHub README](https://github.com/ace-step/ACE-Step-1.5)
- Tutorial LM sizing: "<8GB: No LM or 0.6B"; "8–16GB: 1.7B (default)"; ">16GB: 1.7B or 4B". Larger LMs have more world knowledge, helping long-tail styles and recalling reference melodies. **[Official]** — [Tutorial.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- README VRAM table: 6-8GB → 2B turbo + 0.6B LM (`pt` backend); 8-16GB → 2B turbo/sft + "0.6B for 8-12GB, 1.7B for 12-16GB"; ≥24GB → XL sft + 4B LM "Best quality". **[Official]** — [ACE-Step 1.5 GitHub README](https://github.com/ace-step/ACE-Step-1.5)
- GPU compatibility doc, 8-12 GB = Tier 4: LM allowed "0.6B only", max duration 8 min with LM / 10 min without, max batch 2 with LM / 4 without, INT8 quantization on by default, all models offloaded to CPU when not in use and DiT offloaded between steps. **[Official, applies to the ACE-Step Gradio/Python stack, not ComfyUI]** — [GPU_COMPATIBILITY.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/GPU_COMPATIBILITY.md)
- Note the conflict: Tutorial says 1.7B is the default for 8-16 GB, while the README and GPU_COMPATIBILITY tiers say 0.6B for 8-12 GB. — [Tutorial.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md) vs [GPU_COMPATIBILITY.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/GPU_COMPATIBILITY.md)

**ComfyUI files (Comfy-Org repackage)**
- `checkpoints/ace_step_1.5_turbo_aio.safetensors` 10 GB (the only AIO; there is no SFT/base/XL AIO). **[Official]** — [Comfy-Org HF checkpoints folder](https://huggingface.co/Comfy-Org/ace_step_1.5_ComfyUI_files/tree/main/checkpoints)
- `split_files/diffusion_models/`: `acestep_v1.5_base.safetensors` 4.79 GB, `acestep_v1.5_turbo.safetensors` 4.79 GB, `acestep_v1.5_xl_base_bf16` / `xl_sft_bf16` / `xl_turbo_bf16` 9.97 GB each. No 2B SFT, no turbo-shift variants, and no fp8 files in this folder. **[Official]** — [Comfy-Org HF diffusion_models folder](https://huggingface.co/Comfy-Org/ace_step_1.5_ComfyUI_files/tree/main/split_files/diffusion_models)
- `split_files/text_encoders/`: `qwen_0.6b_ace15` 1.19 GB, `qwen_1.7b_ace15` 3.71 GB, `qwen_4b_ace15` 8.38 GB. **[Official]** — [Comfy-Org HF text_encoders folder](https://huggingface.co/Comfy-Org/ace_step_1.5_ComfyUI_files/tree/main/split_files/text_encoders)
- docs.comfy.org calls the AIO "All-in-one checkpoint file (recommended for most users)"; split alternative = `acestep_v1.5_turbo` (diffusion_models), `qwen_0.6b_ace15` + `qwen_1.7b_ace15` (text_encoders), `ace_1.5_vae` (vae). The page gives no quality difference between AIO and split. **[Official]** — [docs.comfy.org ACE-Step 1.5](https://docs.comfy.org/tutorials/audio/ace-step/ace-step-v1-5)
- ComfyUI code: the ACE 1.5 text-encoder model always holds the 0.6B Qwen (detected by hidden size 1024) for caption and lyric embeddings, plus one selectable LM: `"qwen3_2b"` (the 1.7B, default) or `"qwen3_4b"`. If no larger LM is loaded, audio codes fall back to the 0.6B model. **[Official code]** — [ComfyUI comfy/text_encoders/ace15.py](https://raw.githubusercontent.com/comfyanonymous/ComfyUI/master/comfy/text_encoders/ace15.py)
- docs.comfy.org: the "under 4 GB VRAM configuration runs the DiT alone with the LM planner disabled." **[Official]** — [docs.comfy.org ACE-Step 1.5](https://docs.comfy.org/tutorials/audio/ace-step/ace-step-v1-5)

**Quantized versions**
- GGUF builds exist (e.g. Serveurperso/ACE-Step-1.5-GGUF) but are "pre-quantized GGUF models for acestep.cpp", a C++ runtime; no evidence they load in ComfyUI. **[Community]** — [Serveurperso ACE-Step-1.5-GGUF](https://huggingface.co/Serveurperso/ACE-Step-1.5-GGUF); [vokra ace-step-1.5 GGUF](https://huggingface.co/vokra/ace-step-1.5)
- An ONNX port exists. **[Community]** — [LemOneLabs ACE-Step-v1.5-ONNX](https://huggingface.co/LemOneLabs/ACE-Step-v1.5-ONNX)
- The official Python stack uses INT8 quantization by default on Tiers 1-6a (which includes 8 GB). **[Official]** — [GPU_COMPATIBILITY.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/GPU_COMPATIBILITY.md)

### Inferences
- The AIO size (10 GB ≈ 9.34 GiB) matches turbo DiT 4.79 + 1.7B LM 3.71 + 0.6B TE 1.19 + VAE ≈ 9.7-10 GB, so the AIO most likely bundles the **1.7B LM**, i.e. the user is already running a heavier LM than the official 8 GB tier recommends, relying on ComfyUI's model offloading. (Inference from file sizes; not stated by Comfy-Org.)
- Split files are worth it only to (a) swap in the 0.6B LM for speed/VRAM headroom, (b) try `acestep_v1.5_base` with real CFG, or (c) use DualCLIPLoader-style control. Weights are identical bf16 tensors, so AIO vs split should be bit-identical in quality for the same components.
- 2B SFT is not in the Comfy-Org repackage; using it in ComfyUI would require converting the official HF `ACE-Step/acestep-v15-sft` weights (unverified whether ComfyUI loads the raw official format).
- XL on 8 GB is technically "≥12GB with offload + quantization" officially, so it is out of budget both by project rule and by official spec.

### Gaps
- No official statement of exactly which LM is inside `ace_step_1.5_turbo_aio.safetensors`; inspect the AIO tensor shapes or ComfyUI console log to confirm.
- No fp8 ComfyUI files and no measured quality cost for INT8/GGUF quantization of ACE-Step 1.5 found.
- Whether the turbo-shift1/shift3/continuous variants have ComfyUI-format files: not found in Comfy-Org repo.

## 2. Recommended sampler and LM settings per variant; does base/SFT with more steps beat turbo?

### Takeaway
The user's settings exactly match the official defaults for turbo (8 steps, shift 3, no CFG; LM cfg 2.0, temp 0.85, top_p 0.9, top_k 0). Official docs say base/SFT need 32-64+ steps with CFG ~7 (APG-style guidance in the official stack), but SFT is officially described as having better semantic parsing and *slightly worse* clarity than turbo, and a community parameter sweep in ComfyUI found turbo defaults near-optimal and SFT "thin"/"cheap"-sounding. More turbo steps with euler/simple make little difference. No independent benchmark shows base/SFT at high steps clearly beating turbo at 8.

### Cited Findings
**Official defaults (ACE-Step Python/Gradio)**
- GenerationParams defaults: inference_steps 8 (turbo range 1-20; base recommended 32-64, range 1-200), guidance_scale 7.0 (non-turbo only, typical 5.0-9.0), shift 1.0 default but "use 3.0 for turbo" (not auto-corrected), infer_method "ode" (Euler, deterministic), use_adg False (base only), cfg_interval 0.0-1.0. **[Official]** — [INFERENCE.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/INFERENCE.md)
- LM defaults: lm_temperature 0.85, lm_cfg_scale 2.0, lm_top_p 0.9, lm_top_k 0 (disabled; typical 40-100), lm_negative_prompt "NO USER INPUT", thinking True, use_cot_metas True, use_cot_caption True, use_cot_language True, batch_size 2, audio_format "flac". **[Official]** — [INFERENCE.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/INFERENCE.md)
- Best-practice tips: "Use turbo model with `inference_steps=8`" for speed; "Use base model with `inference_steps=64` or higher" for quality; set shift=3.0 for base too "for better timestep distribution"; guidance_scale auto-corrected to 1.0 on turbo. **[Official]** — [INFERENCE.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/INFERENCE.md)
- Diffusers pipeline defaults: turbo 8 steps / CFG ignored / shift 3.0; base and sft default guidance 7.0, shift 3.0; "Base and SFT use the learned `null_condition_emb` for classifier-free guidance (APG, not vanilla CFG). Users commonly override `num_inference_steps` to 30–60 on base/sft for higher quality." Shift valid values listed as 1.0, 2.0, 3.0. **[Official/HF]** — [Diffusers ACE-Step docs](https://huggingface.co/docs/diffusers/v0.39.0/api/pipelines/ace_step)
- Tutorial: turbo is "the first choice"; SFT's "detail expression and semantic parsing will be better" but "audio clarity may be slightly inferior to Turbo"; base "has the strongest plasticity" (for fine-tuning). Higher CFG = more prompt adherence but may overfit. Higher shift = "draw outline first then fill details"; lower shift spends effort on detail. **[Official]** — [Tutorial.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- Model-zoo quality ratings put turbo ("Very High") above sft ("High") and base ("Medium") for the 2B family. **[Official]** — [ACE-Step 1.5 GitHub README](https://github.com/ace-step/ACE-Step-1.5)
- The technical report evaluates only the distilled 8-step, shift 3, no-CFG configuration; no turbo vs sft vs base comparison is published. **[Official]** — [arXiv 2602.00744](https://arxiv.org/html/2602.00744)

**ComfyUI node defaults (match user's settings)**
- TextEncodeAceStepAudio1.5 defaults: seed 0, bpm 120 (10-300), duration 120.0, timesignature options 2/3/4/6, language 'en' (51 options), keyscale 34 options, generate_audio_codes True, cfg_scale 2.0, temperature 0.85, top_p 0.9, top_k 0 (0-100), min_p 0.000. EmptyAceStep1.5LatentAudio: seconds 120.0, batch_size 1; latent length = round(seconds × 48000 / 1920). **[Official code]** — [ComfyUI comfy_extras/nodes_ace.py](https://raw.githubusercontent.com/comfyanonymous/ComfyUI/master/comfy_extras/nodes_ace.py)

**Community tests in ComfyUI**
- Parameter sweep (turbo, turbo-shift1/shift3/continuous, SFT; base excluded): 8 steps with euler + simple is "basically sufficient"; 50 steps with euler made little difference; 1-2 steps fail. With karras / sgm_uniform / ddim_uniform / exponential schedulers "8 is not enough" (use 20-50). dpm++ 2M + karras at 8 steps produced a pitch artifact that disappeared at 50 steps. **[Community]** — [note.com cityedge: Detailed Verification of ACE Step v1.5 Model Parameters](https://note.com/sora_papa/n/ne79b3afda899?hl=en)
- Same source: default turbo has "the best balance of creativity and semantics"; shift1 "flashy"; shift3 clearer but accompaniment "understated"; continuous at 50 steps "might actually be better". SFT at CFG 10 "completely collapse[d]"; CFG 0.5 broke pronunciation; CFG 2 had "relatively solid" pronunciation but sounded cheaper; SFT judged "thin"/"cheap" and hard to master in ComfyUI; conclusion: defaults are tuned close to best for casual use. **[Community]** — [note.com cityedge](https://note.com/sora_papa/n/ne79b3afda899?hl=en)
- Other community guides recommend iterating on turbo then rendering finals on SFT, and report that raising CFG on SFT reduces pronunciation errors; a Japanese blog ranks turbo > sft > base. These conflict with each other on whether SFT is a "finishing" model. **[Community]** — [Differences between ACE-STEP1.5XL Turbo, SFT, and Base (note.com)](https://note.com/crimsonhard/n/n98e2ae063e43?hl=en); [Patreon: How to use ACE-Step 1.5 and 1.5 XL in ComfyUI](https://www.patreon.com/u78242157/posts/how-to-use-ace-1-150280418)

### Inferences
- For the user's 2B-only budget, the current turbo template settings are already the official optimum; gains are more likely from takes/seed selection, caption/lyric hygiene and metadata consistency than from sampler changes.
- If experimenting with `acestep_v1.5_base` in ComfyUI: KSampler cfg ~5-7, 32-64 steps, shift 3.0, euler/simple. ComfyUI's KSampler uses vanilla CFG, whereas the official stack uses APG/ADG for base/sft, so ComfyUI results at high CFG may be harsher than the official app's (inferred from the Diffusers note that base/sft use APG, plus the community report of collapse at CFG 10).
- Raising turbo to 12-20 steps is cheap to try but the only test found showed no audible gain with euler/simple.

### Gaps
- No controlled A/B (blind listening or metric) of turbo-8 vs base-64 vs sft-50 in ComfyUI found.
- Whether ComfyUI implements APG/ADG for ACE 1.5 base/sft natively: not confirmed.
- No Reddit benchmark threads surfaced in searches.

## 3. What generate_audio_codes does and when to turn it off

### Takeaway
`generate_audio_codes` runs the 5Hz LM (the 1.7B, or 4B/0.6B if loaded) to autoregressively sample 5 semantic audio tokens per second of song (600 tokens for 120 s), using LM-side CFG against a negative prompt, and feeds those codes to the DiT as a structural/melodic plan. ComfyUI's version does not have the LM write its own metadata or rewrite the caption (the BPM/key/time-signature you type are injected as the "thinking" block). Turn it off when supplying reference audio, or for speed/VRAM; expect weaker structure and lower quality without it.

### Cited Findings
- Node tooltip: "Enable the LLM that generates audio codes. This can be slow but will increase the quality of the generated audio. Turn this off if you are giving the model an audio reference." **[Official code]** — [ComfyUI nodes_ace.py](https://raw.githubusercontent.com/comfyanonymous/ComfyUI/master/comfy_extras/nodes_ace.py)
- In ComfyUI: `tokens_duration = duration * 5` (5 tokens/s); min_tokens = max_tokens so the loop always runs for the full duration (early EOS effectively disabled); if cfg_scale ≠ 1.0, a negative prompt pass runs and logits are combined `uncond + cfg_scale × (cond − uncond)`; temperature > 0 samples with `torch.multinomial`, temperature 0 uses argmax (deterministic). **[Official code]** — [ComfyUI ace15.py](https://raw.githubusercontent.com/comfyanonymous/ComfyUI/master/comfy/text_encoders/ace15.py)
- In ComfyUI the metadata (bpm, duration, keyscale, timesignature) is written as YAML inside `<think>...</think>` in the LM prompt as *input*; the negative prompt uses an empty think block. When False, the code step is skipped but text embeddings are still produced. **[Official code]** — [ComfyUI ace15.py](https://raw.githubusercontent.com/comfyanonymous/ComfyUI/master/comfy/text_encoders/ace15.py)
- Technical report: FSQ tokenizer compresses 25 Hz latents into 5 Hz discrete codes (codebook ≈64k); the LM is trained as a "Composer Agent" that produces chain-of-thought metadata (BPM, key, duration, structure) before audio codes, with Planner / Listener / Co-Pilot / Refiner modes; LM refined with GRPO (reward weights style 50%, lyrics 30%, metadata 20%). **[Official]** — [arXiv 2602.00744](https://arxiv.org/html/2602.00744)
- Official tutorial: "the LM is not required"; you can skip LM planning by turning off `thinking`; with thinking on, "LM has weaker caption generalization than DiT", so unusual prompts give fewer pleasant surprises. Audio codes can be reused in Cover mode to make variants. **[Official]** — [Tutorial.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- Official inference doc: consider disabling thinking when you already have precise metadata, need faster generation, or want full manual control; LM is auto-skipped for cover, repaint and extract tasks. **[Official]** — [INFERENCE.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/INFERENCE.md)
- LM "copy melody" capability: 0.6B Weak, 1.7B Medium, 4B Strong. **[Official]** — [ACE-Step 1.5 GitHub README](https://github.com/ace-step/ACE-Step-1.5)

### Inferences
- Because ComfyUI injects user metadata rather than letting the LM generate it, the user's locked BPM/Key/Time Signature are honored at the LM stage; keeping them consistent with the caption matters (see failure modes).
- LM cost scales linearly with duration (5 tokens/s with no early stop), so long drafts pay a proportional LM time cost; for quick sketches, shorter durations or the 0.6B LM cut time.
- Unusual/genre-blend captions (e.g. Southern Gothic + Appalachian) might benefit from occasional takes with codes off, since the tutorial says the LM generalizes captions worse than the DiT; this is a hypothesis to A/B, not documented.

### Gaps
- No quantitative comparison of codes on vs off (or 0.6B vs 1.7B LM) in ComfyUI found.
- Effect of top_k / min_p changes on music quality not documented beyond "typical top_k 40-100".

## 4. Seed strategy

### Takeaway
Quality varies a lot by seed ("some seeds are just terrible"); both official and Comfy sources frame generation as a lottery and recommend batches (official 2-8; Comfy blog 8-16) and picking the best. In ComfyUI there are two independent seeds: the TextEncode seed (LM audio-code sampling) and the KSampler seed (DiT noise). Changing the caption changes the LM prompt and conditioning, so a fixed seed will not reliably preserve melody/structure; to keep structure while changing style, reuse audio codes (Cover mode) or fix the LM path.

### Cited Findings
- Sources of randomness: DiT initial noise, LM sampling when lm_temperature > 0, and SDE noise. "We recommend fixing random factors when tuning." "Treat generation process as 'gacha' or 'treasure hunting'." Use batch_size 2, 4 or 8 and screen by DiT Lyrics Alignment Score. **[Official]** — [Tutorial.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- For consistency: use_random_seed=False, fixed seed, lm_temperature ~0.7-0.85. For diversity: random seeds, lm_temperature ~0.9-1.1, batch_size > 1. **[Official]** — [INFERENCE.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/INFERENCE.md)
- Comfy blog: set batch_size to 8 or 16 and pick the best result since outputs can be inconsistent; start with 90-120 s durations; 180+ s may need multiple batches. **[Official]** — [Comfy blog: ACE-Step 1.5 in ComfyUI](https://blog.comfy.org/p/ace-step-15-is-now-available-in-comfyui)
- ComfyUI: the TextEncode seed seeds `torch.multinomial` for LM sampling only; temperature 0 (argmax) makes the LM deterministic. **[Official code]** — [ComfyUI ace15.py](https://raw.githubusercontent.com/comfyanonymous/ComfyUI/master/comfy/text_encoders/ace15.py)
- A ComfyUI contributor noted that changes to the prompt formatting "will change seeds" (i.e., the same seed gives a different song after encoder-format changes) and pointed to a `RawTextEncodeAce15` node for exact prompt control. — [ComfyUI issue #12375](https://github.com/Comfy-Org/ComfyUI/issues/12375) **[Official contributor comment]**
- Community: in a 1-10 seed sweep one seed (6) was clearly most usable; changing seeds on SFT did not fix its thin sound. **[Community]** — [note.com cityedge](https://note.com/sora_papa/n/ne79b3afda899?hl=en)
- Community: "some seeds are just terrible"; one reporter could not get a high-quality ambient track in 48 attempts. **[Community]** — [ComfyUI issue #12375](https://github.com/Comfy-Org/ComfyUI/issues/12375)

### Inferences
- Practical scheme: draft 4-8 takes per caption (batch or seed sweep) at turbo-8; fix both seeds when A/B-testing a single parameter; keep a log of winning (LM seed, KSampler seed, caption, metadata) since ComfyUI updates can change what a seed produces.
- Same seeds + small caption edit: since the caption text enters the LM prompt and the 0.6B conditioning, audio codes will differ and the song will likely change materially; only exact repeats are reproducible. For "same song, different style", the documented route is Cover mode with reused audio codes (not exposed as a simple native ComfyUI node at time of the Comfy blog).
- ComfyUI version upgrades can change output for a fixed seed (encoder format changes), so archive the WAV, not just the seed.

### Gaps
- No quantitative measurement of seed variance (e.g., % of usable takes) found.
- No source directly tested "same seed, changed caption" preservation of melody/voice for ACE-Step 1.5.

## 5. LoRAs for ACE-Step 1.5

### Takeaway
LoRA/LoKr training is officially supported (Gradio "LoRA Training" tab; ComfyUI docs list LoRA personalization), and a handful of community LoRAs exist on Hugging Face, but no sizeable Civitai LoRA ecosystem was found. Official training needs 16 GB minimum (20 GB recommended); community toolkit Side-Step claims ~7 GB baseline with gradient checkpointing, so 8 GB training is borderline/unverified. No source confirmed the exact native ComfyUI node for loading ACE 1.5 LoRAs.

### Cited Findings
- README feature table: "One-click annotation & training in Gradio. 8 songs, 1 hour on 3090 (12GB VRAM)"; abstract says a LoRA can be trained "from just a few songs". **[Official]** — [ACE-Step 1.5 GitHub README](https://github.com/ace-step/ACE-Step-1.5)
- LoRA tutorial: 16 GB minimum ("longer songs may cause out-of-memory errors"), 20 GB+ recommended, typically ~17 GB during training; guidance "~100 songs → 500 epochs; 10–20 songs → 800 epochs"; LR 1e-4, batch 1, grad accum 4; LoKr alternative (LR 0.03, 500 epochs, dim 64, alpha 128, DoRA on) is "over 10 times faster" (an hour → 5 minutes). After training, reload models "do not select the LM model" and load the LoRA. **[Official]** — [LoRA_Training_Tutorial.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/LoRA_Training_Tutorial.md)
- Official tutorial recommends Base for fine-tuning ("Base has the strongest plasticity"); example LoRA trained on 20+ "Happy New Year" songs. **[Official]** — [Tutorial.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- ComfyUI docs: "Lightweight personalization through LoRA training in ComfyUI"; "Training a LoRA on a few songs is enough to capture your own style." No loader node named. **[Official]** — [docs.comfy.org ACE-Step 1.5](https://docs.comfy.org/tutorials/audio/ace-step/ace-step-v1-5)
- Community LoRAs on HF: ambient_dream1 (trained on acestep-v15-turbo with the 4B LM, ~12 min of audio across 10 instrumental tracks); TTS-AGI acestep-vocals-lora. **[Community]** — [LNicolae ACE-Step-v1.5-ambient_dream1-LoRA](https://huggingface.co/LNicolae/ACE-Step-v1.5-ambient_dream1-LoRA); [TTS-AGI acestep-vocals-lora](https://huggingface.co/TTS-AGI/acestep-vocals-lora)
- Side-Step: standalone toolkit claiming "corrected LoRA and LoKR fine-tuning implementations that address fundamental bugs in the original ACE-Step trainer"; a guide says gradient checkpointing reduces baseline VRAM to "~7 GB before the optimizer state is even added" and runs on RTX 3060 up to H100. One user reported ~14 h on an RTX 3080 Ti laptop (16 GB). **[Community]** — [rentry ACE-Step 1.5 LoRA Training Tutorial](https://rentry.co/s8fg8ber); [Pinokio post](https://pinokio.co/posts/01kj9pm008yrxm3gy5h5ma24f5)
- A Civitai workflow page advertises LoRA-capable text-to-music for ACE-Step 1.5 (points users to RunComfy for node requirements). **[Community]** — [Civitai model 2507187](https://civitai.com/models/2507187)

### Inferences
- On the 8 GB laptop 4070, training a Briar & Brimstone style LoRA locally is at best a Side-Step/LoKr experiment with short clips; a rented 16-24 GB GPU is the realistic route.
- Native ComfyUI loading likely works through the generic model-only LoRA loader if the LoRA uses ComfyUI-compatible key names, but this is unverified; check `/object_info` and test.

### Gaps
- No confirmed native ComfyUI LoRA loader procedure for ACE 1.5 found.
- No genre LoRAs for country/Southern Gothic/Appalachian found.
- No verified 8 GB training report.

## 6. Known quality failure modes and documented fixes

### Takeaway
Officially documented failure causes are caption/metadata conflicts, overlong tag strings sung as lyrics, extended vowels, extreme BPMs / rare keys, very long durations (repetition/structure issues), and SFT clarity / turbo-shift3 dryness. Vocal quality is an acknowledged weak point. A ComfyUI-side regression (v0.12.3) produced glitches/noise bursts/loops and was fixed by v0.13.0; leftover custom-node folders also caused it. No official fix exists for "endless vamping" endings; it is not specifically documented.

### Cited Findings
- Caption-lyric conflicts: "Models are not good at resolving conflicts"; keep them consistent; resolve style conflicts by repeating the preferred element or making it a temporal evolution. **[Official]** — [Tutorial.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- Overlong tags: "The model might mistake tag content as lyrics to sing" — keep structure tags short. **[Official]** — [Tutorial.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- Metadata vs caption mismatch ("slow ballad" with bpm=160) confuses the model; "Don't write tempo, BPM, key, and other metadata information in Caption." **[Official]** — [Tutorial.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- Extended vowels: "effects are unstable, sometimes ignored or mispronounced"; extreme BPM "may be unstable"; "rare keys may be ignored or shifted"; "very long generation may have repetition or structure issues"; short (30-60 s) and medium (2-4 min) are stable. **[Official]** — [Tutorial.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- Lyric writing: "6-10 syllables per line", similar counts (±1-2) for lines in the same position; blank lines between sections; uppercase for higher vocal intensity. **[Official]** — [Tutorial.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md)
- Pronunciation: community found SFT CFG controls lyric pronunciation (CFG 0.5 broke it; CFG 2 fairly solid; CFG 10 collapsed). **[Community]** — [note.com cityedge](https://note.com/sora_papa/n/ne79b3afda899?hl=en)
- Vocals as weak point: report lists future work on "enhancing acoustic richness" and "refining lyric alignment"; style-align 39.1 and lyric-align 26.3 vs Suno-v5 46.8 / 34.2. **[Official]** — [arXiv 2602.00744](https://arxiv.org/html/2602.00744)
- ComfyUI regression: glitchy/harsh sounds, "inappropriately loud bursts of noise", "strange looping patterns" after v0.12.2 → v0.12.3 with the official checkpoint template; contributor blepping admitted a "caption" inclusion bug ("That was my fault"), fixed in git; reporter confirmed artifacts gone in v0.13.0 (closed 2026-02-12). Other users traced glitches to a custom node pack whose leftover `custom_nodes` folder had to be deleted. **[Official issue tracker; mixed official/community comments]** — [ComfyUI issue #12375](https://github.com/Comfy-Org/ComfyUI/issues/12375)
- Sampler/scheduler mismatch: non-simple schedulers (karras etc.) at 8 steps give artifacts (pitch error) fixed at 50 steps. **[Community]** — [note.com cityedge](https://note.com/sora_papa/n/ne79b3afda899?hl=en)
- Dry/understated sound from turbo-shift3; thin sound from SFT. **[Official + Community]** — [Tutorial.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/Tutorial.md); [note.com cityedge](https://note.com/sora_papa/n/ne79b3afda899?hl=en)

### Inferences
- Because ComfyUI's LM always generates exactly `duration × 5` codes with early stop disabled, the song is forced to fill the whole requested duration; requesting more seconds than the lyrics need plausibly drives instrumental vamping/repetition at the end. Matching duration to lyric length (or trimming in post, as the repo's `Set-SongEnd.ps1` suggests) is the logical mitigation. (Inference from code; not documented.)
- Keep BPM/key consistent between the TextEncode fields and the caption wording (the project's locked-BPM approach is aligned with official guidance, provided the caption doesn't contradict it).
- Run ComfyUI ≥ v0.13.0 (user is on 0.47, well past the fix) and keep custom_nodes clean when diagnosing artifacts.

### Gaps
- No documented fix for endless vamping endings, tempo drift within a song, or genre drift specifically for 1.5.
- No source for "muddy/lo-fi" mixes beyond variant choice.

## 7. Output sample rate, VAE quality, tiled decode

### Takeaway
ACE-Step 1.5 outputs 48 kHz stereo from a 64-dim, 25 Hz latent VAE (1920× compression). The official stack falls back from GPU tiled decode to CPU decode when VRAM is short; no source quantifies any quality difference from tiled decode.

### Cited Findings
- VAE "compresses 48kHz stereo audio into a compact 64-dimensional latent space at 25Hz", 1920× compression; trained 600k steps on 120 A100s. **[Official]** — [arXiv 2602.00744](https://arxiv.org/html/2602.00744)
- Diffusers: `pipe.sample_rate` 48000 Hz and 25 latents per second for released checkpoints; VAE is AutoencoderOobleck. **[Official/HF]** — [Diffusers ACE-Step docs](https://huggingface.co/docs/diffusers/v0.39.0/api/pipelines/ace_step)
- ComfyUI latent: `[batch, 64, round(seconds × 48000 / 1920)]`. **[Official code]** — [ComfyUI nodes_ace.py](https://raw.githubusercontent.com/comfyanonymous/ComfyUI/master/comfy_extras/nodes_ace.py)
- Official stack VAE decode fallback: "GPU tiled decode → GPU decode with CPU offload → full CPU decode." **[Official]** — [GPU_COMPATIBILITY.md](https://github.com/ACE-Music/ACE-Step-1.5/blob/main/docs/en/GPU_COMPATIBILITY.md)

### Inferences
- Pipeline should keep 48 kHz WAV end to end (consistent with the project's lossless rule); resampling to 44.1 kHz should happen only at release mastering if needed.
- Tiled decode with overlap is typically near-transparent, but seams are possible at tile boundaries; if heard, use non-tiled VAEDecodeAudio (8 GB should handle a 2-4 min decode given ComfyUI offloading the DiT/LM first).

### Gaps
- No measurement of tiled vs non-tiled decode quality for ACE-Step 1.5 VAE.
- ACE-Step v1 (3.5B) VAE/sample-rate details were not researched (out of scope).
