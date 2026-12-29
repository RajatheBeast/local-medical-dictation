# Local Medical Dictation

A 100% offline, native macOS SwiftUI app for turning rough or semi-organized clinical dictation into a polished, copy-paste-ready **CTU Admission Note** — built for Apple Silicon Macs (runs smoothly on 16 GB RAM, e.g. M1 Pro).

**Zero patient data (PHI) ever leaves your Mac.** Both speech-to-text and clinical note generation run strictly on-device.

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
| `⌘N` | Save current note to History & start New Dictation |
| `⇧⌘D` | Start / Stop local Whisper medical dictation |
| `⌘↩` | Generate CTU Admission Note |
| `⇧⌘C` | Copy generated note to clipboard |
| `⌘1` / `⌘2` | Switch between Scribe and History tabs |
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
