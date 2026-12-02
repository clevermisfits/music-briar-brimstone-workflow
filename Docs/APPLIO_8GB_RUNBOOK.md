# Applio RVC training on an 8 GB GPU

How to train a custom RVC voice in Applio that loads in ComfyUI's TTS-Audio-Suite nodes (Graph B) and fits in 8 GB of VRAM.

The settings tables below use the labels from Applio's browser (Gradio) interface, taken from its source (`tabs/train/train.py`, main branch, checked November 2026). This studio has **Applio Desktop v1.0.9** installed, which names some steps differently: see [Using Applio Desktop](#using-applio-desktop) for where each setting lives there. The values are the same in both. If a label in your version does not match, look for the setting by meaning, not position.

## Before you start

0. Record the takes: what to sing and say, and how, is in [VOICE_RECORDING_GUIDE.md](VOICE_RECORDING_GUIDE.md).
1. Clean the dataset. Applio reads every file in the dataset folder, so run:

   ```powershell
   pwsh -File Scripts/Prep-VocalDataset.ps1 -SourceDir <folder of raw takes> -HoldoutClip <one take to keep out>
   ```

   This writes 40 kHz, 16-bit, mono WAVs to `<MediaRoot>\RawVocals\Cleaned`, and the held-out take to `<MediaRoot>\RawVocals\test_clip.wav`. Aim for at least 10 minutes of clean, dry vocals (no reverb, no backing track).

2. Close ComfyUI, MorningDAW and anything else using the GPU. Training needs most of the 8 GB.

## Using Applio Desktop

Applio Desktop v1.0.9 (installed in the folder set as `ApplioRoot` in `studio.config.local.json`). Its labels come from Applio's Desktop documentation (screenshots of 1.0.7). Rows marked **check on screen** are not confirmed by the docs: confirm them the first time and update this table.

Go to the **Training** workspace and use **Manual Training Setup**, not **Start Automatic Training**, so you can set and check every value below.

| Runbook step / setting | Where it is in Desktop | Value | Status |
|---|---|---|---|
| Model Name | Model Name | e.g. `myvoice` | Documented |
| Sampling Rate | Sampling Rate (32 / 40 / 44.1 / 48 kHz) | `40` kHz | Documented |
| Vocoder | Vocoder | `HiFi-GAN`, **never RefineGAN** (it will not load in Graph B) | **Check on screen**: which vocoders Desktop lists |
| Dataset Path | Dataset selection, then "Use this dataset for training" | `<MediaRoot>\RawVocals\Cleaned` | **Check on screen**: how to point it at a folder |
| Prepare Dataset → Preprocess Dataset | Preprocess Dataset → **Run Preprocess** | Audio cutting automatic; noise filter off | Noise filter / cutting options: **check on screen** |
| Extract Features | Extract Features → **Run Extraction** | Pitch method `rmvpe`; Embedder `contentvec` | Embedder documented; **pitch method: check on screen** |
| Batch Size | Model Training → Batch Size | `4` (`2` on out-of-memory) | Documented |
| Save Every Epoch | Save Every Epoch / Save Every Weights | `10`, Save Every Weights on | Documented |
| Total Epoch | Total Epoch | `200` (150–250) | Documented |
| Pretrained | Pretrained G/D | the default 40k pretrained models | Documented |
| Fresh Training | Fresh Training | off, unless restarting a model | Documented |
| Cache Dataset in GPU | not named in the docs | off | **Check on screen** |
| Checkpointing | not named in the docs ("checkpointing where supported") | on only if batch size 2 still runs out of memory | **Check on screen** |
| Start Training | Model Training → **Start Training** | | Documented |
| Generate Index | **Generate Index** | Auto | Documented |
| Export Model | **Models** → **Export** (the `.pth` and `.index`) | | Documented |

Desktop keeps its Python, models and training output in the `data` folder next to `applio-desktop.exe`, so the files to deploy are under that folder rather than an Applio `logs\` folder next to a browser install. Use **Models → Export** to get them, then run `Deploy-VoiceModel.ps1`.

If first-run setup or a later dependency check fails, use **Install / Repair** in Desktop rather than changing PyTorch by hand.

## Settings

### 1. Model Settings

| Setting | Value | Why |
|---|---|---|
| Model Name | short, no spaces, e.g. `myvoice` | Becomes the folder `logs\<name>` and the start of the output file names. |
| Sampling Rate | `40000` | Matches the dataset and the 40k RVC v2 pretrained models. |
| Vocoder | `HiFi-GAN` | **Do not pick `RefineGAN`.** TTS-Audio-Suite's RVC engine only implements the standard RVC v2 HiFi-GAN decoder (its code has no RefineGAN support), so a RefineGAN model will not load in Graph B. Picking RefineGAN also changes the sample-rate choices to 24k/32k. |
| Architecture | leave as `RVC` (hidden in the Gradio UI) | `RVC` is RVC v2. There is no separate v1/v2 selector any more. |

### 2. Prepare Dataset (Desktop: "Run Preprocess")

| Setting | Value | Why |
|---|---|---|
| Dataset Path | `<MediaRoot>\RawVocals\Cleaned` (type or paste the full path) | The cleaned set. Never point it at the raw takes. |
| Audio cutting | `Automatic` (default) | Slices long takes into training chunks. |
| Noise filter | **off** | The prep script already applied the high-pass filter; filtering again thins the voice. |
| Normalization mode | `none` or `post` (default) | Files are already peak-normalized to -1 dB; either is fine. |

Click **Preprocess Dataset** and wait for it to finish without errors.

### 3. Extract Features (Desktop: "Run Extraction")

| Setting | Value | Why |
|---|---|---|
| Pitch extraction algorithm | `rmvpe` (default) | Robust pitch tracking for singing, and the default in TTS-Audio-Suite's RVC Pitch Options node, so training and conversion match. |
| Embedder Model | `contentvec` (default) | The standard RVC v2 embedder, which the ComfyUI side expects. |

Click **Extract Features**.

### 4. Train Model

| Setting | Value | Why |
|---|---|---|
| Batch Size | `4` (default) | Fits 8 GB. If training stops with a CUDA out-of-memory error, drop to `2`. |
| Save Every Epoch | `10` | Gives checkpoints to audition. |
| Total Epoch | `200` (start here; useful range 150–250) | Stop early if the auditions stop improving. |
| Cache Dataset in GPU | **off** (default) | Caching uses VRAM that 8 GB cannot spare. |
| Checkpointing | off at first; **turn on if you hit out-of-memory at batch size 2** | Reduces VRAM use but trains more slowly. Applio only turns it on automatically for cards under 6 GB, so on 8 GB you must tick it yourself. |
| Pretrained | on (default) | Starts from the 40k pretrained models; needed for small datasets. |
| Save Every Weights | on (default) | Writes a small inference `.pth` at each save point, so you can audition them. |
| Save Only Latest | on (default) | Keeps only the latest G/D checkpoints, saving disk space. Does not delete the small inference weights. |
| Fresh Training | off, unless restarting a model from scratch | It deletes earlier weights for this model name. |

Tick **I agree to the terms of use**, then **Start Training**.

### Generate the index

When training is done (or stopped at the checkpoint you like), set **Index Algorithm** to `Auto` (default) and click **Generate Index**. Check that the output box reports success and that a `.index` file appears in `logs\<name>\`. The voice swap works without one, but the index makes the result sound more like you.

## Auditioning checkpoints

1. Every 10 epochs, a new inference `.pth` appears in `logs\<name>\`.
2. In Applio's inference tab, convert `<MediaRoot>\RawVocals\test_clip.wav` with that checkpoint (pitch method `rmvpe`, no transpose). The test clip was never used for training, so it shows how the model handles new material.
3. Listen for: the voice sounding like you, clear consonants, no metallic buzz or breathy hiss, and steady pitch on held notes.
4. Pick the earliest checkpoint where quality stops improving. Later is not always better: an over-trained model starts to sound harsh or robotic.

## Files to deploy

- **Use:** the small inference `.pth` for your chosen epoch, plus the `.index` from `logs\<name>\`. In the Export Model step, the **Pth file** and **Index File** dropdowns list them.
- **Do not use:** `G_*.pth` and `D_*.pth`. These are training checkpoints for resuming, not voice models; `Deploy-VoiceModel.ps1` refuses them.

Then copy them into ComfyUI and your archive:

```powershell
pwsh -File Scripts/Deploy-VoiceModel.ps1 -PthPath <path to .pth> -IndexPath <path to .index> -ModelName myvoice
```

In ComfyUI, refresh the node definitions (press `R`, or restart). The model appears as `local:myvoice.pth` in **Load RVC Character Model** (TTS-Audio-Suite prefixes models found on disk with `local:`; names without the prefix are its download catalogue). Leave **index_mode** on `auto` and it picks `myvoice.index`.

## Troubleshooting

| Symptom | Fix |
|---|---|
| `CUDA out of memory` at start of training | Batch Size `2`; still failing, tick Checkpointing; check nothing else is using the GPU (`nvidia-smi`). |
| Voice sounds muffled or underwater | Too few epochs or too little data; train longer or add more clean takes. |
| Harsh, metallic or robotic voice | Over-trained; go back to an earlier checkpoint. |
| Breaths and noise come through loudly | The dataset has noise or reverb; re-record or clean those takes, then retrain. |
| Model missing in ComfyUI dropdown | Check it is in `RvcModelsDir` (from `studio.config.local.json`), then refresh ComfyUI. |
