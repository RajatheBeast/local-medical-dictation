# Local Medical Dictation

A 100% offline, native macOS SwiftUI app for turning rough or semi-organized clinical dictation into a polished, copy-paste-ready **CTU Admission Note** — built for Apple Silicon Macs (runs smoothly on 16 GB RAM, e.g. M1 Pro).

**Zero patient data (PHI) ever leaves your Mac.** Both speech-to-text and clinical note generation run strictly on-device.

---

## Features

- **100% Local AI Pipeline**:
  - **Note Generation**: [`qwen3:8b`](https://ollama.com/library/qwen3) via local [Ollama](https://ollama.com/) (`http://127.0.0.1:11434`, ~20–30 tok/s on M1 Pro 16 GB).
  - **Medical Voice Dictation**: [`whisper.cpp`](https://github.com/ggml-org/whisper.cpp) (`whisper-cli` with Apple Silicon Metal acceleration) using `ggml-large-v3-turbo-q5_0.bin` (~547 MB) seeded with an Internal Medicine / CTU medical vocabulary prompt (`--carry-initial-prompt`). Temporary WAV recordings are automatically deleted immediately after transcription.
- **Two-Pane Clinical Workflow**:
  - **Left Pane**: Dictate directly via local Whisper (`⇧⌘D`), use macOS Dictation, or paste rough notes; quick Attending field (`Dr. ___`).
  - **Right Pane**: Live-streaming editable CTU Admission Note with one-click **Copy Note (`⇧⌘C`)** ready for your EMR.
- **Draft Impression & Plan Toggle**:
  - **ON**: Prioritizes your dictated assessment/plan first, incorporates dictated lab values into the relevant issues, and drafts a structured Canadian IM R1 starting scaffold (etiology differential, status, inpatient workup, Canadian SI targets such as Hgb > 70 g/L) for briefly noted issues.
  - **OFF (Scribe Only)**: Organizes your dictation cleanly and still lists every `# Issue` mentioned in point form without adding unmentioned plans or workup.
- **EMR-Ready Formatting**:
  - Always generates an `ID:` statement.
  - Preserves EMR smartphrases verbatim (`[Home Medications]`, `,,meds`, `[Active Allergies ST]`, `[Code Status Order ST]`, `,,mh_vitals`, `,,all_labs24`, `*cultures`, `,,all_imaging48`, `IMPROVE score _▼. Plan: _▼.`).
  - Keeps `Laboratory Investigations:` clean with only `,,all_labs24` so you can pull all labs with your EMR dot command, while still using dictated labs in your HPI and Assessment/Plan.
  - Under `Physical Exam:`, includes only systems/findings you actually dictated (no unmentioned boilerplate).
  - Plain-text output with no Markdown bolding.
- **Customizable Template & Model Picker**: Edit your note template, medical vocabulary prompt, or switch between any locally installed Ollama models from the toolbar.

---

## Requirements

- **macOS 14 (Sonoma) or newer** on **Apple Silicon** (M1/M2/M3/M4, **16 GB RAM recommended**)
- **~6 GB free disk space** (~5.2 GB for `qwen3:8b`, ~547 MB for Whisper `large-v3-turbo-q5_0`)
- [Homebrew](https://brew.sh/)
- Xcode Command Line Tools (`xcode-select --install`)

---

## Installation

### Option 1: One-Command Installer (Recommended)

```bash
git clone https://github.com/RajatheBeast/local-medical-dictation.git
cd local-medical-dictation
./scripts/install.sh
```

The installer automatically:
1. Installs `ollama` and `whisper-cpp` via Homebrew (if not already installed).
2. Starts the local Ollama service and pulls `qwen3:8b`.
3. Downloads the quantized Whisper `ggml-large-v3-turbo-q5_0.bin` model into `~/Library/Application Support/CTUScribe/models/`.
4. Compiles the native SwiftUI app with its stethoscope icon and installs **Local Medical Dictation.app** into `/Applications`.

Then open **Local Medical Dictation** from Spotlight or `/Applications`.

---

### Option 2: Manual Step-by-Step Setup

1. **Install Homebrew dependencies:**
   ```bash
   brew install ollama whisper-cpp
   ```
2. **Start Ollama and pull the default local model:**
   ```bash
   brew services start ollama
   ollama pull qwen3:8b
   ```
3. **Download the local Whisper speech model:**
   ```bash
   mkdir -p "$HOME/Library/Application Support/CTUScribe/models"
   curl -L -o "$HOME/Library/Application Support/CTUScribe/models/ggml-large-v3-turbo-q5_0.bin" \
     "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo-q5_0.bin"
   ```
4. **Build and install the macOS app:**
   ```bash
   ./scripts/build-app.sh
   cp -R "dist/Local Medical Dictation.app" "/Applications/"
   open "/Applications/Local Medical Dictation.app"
   ```

---

## Keyboard Shortcuts

| Shortcut | Action |
|---|---|
| `⇧⌘D` | Start / Stop local Whisper medical dictation |
| `⌘↩` | Generate CTU Admission Note |
| `⇧⌘C` | Copy generated note to clipboard |
| `⌘N` | Clear input & output for a new patient |
| `⌘,` | Open Template, Whisper & Ollama settings |

---

## Switching or Adding Local Models

You can pull additional local models via Ollama and select them from the **Model** dropdown in the app toolbar:

```bash
# Stronger clinical reasoning (tighter on 16 GB RAM — best with fewer browser tabs open)
ollama pull gemma3:12b
```

---

## Clinical Safety Notice

Local Medical Dictation is a documentation aid. **Always review and verify all generated clinical text, doses, differentials, and plans before signing any note in your EMR.**
