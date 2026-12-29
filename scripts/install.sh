#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
MODELS_DIR="$HOME/Library/Application Support/CTUScribe/models"
WHISPER_MODEL="ggml-large-v3-turbo-q5_0.bin"
WHISPER_URL="https://huggingface.co/ggerganov/whisper.cpp/resolve/main/$WHISPER_MODEL"
OLLAMA_MODEL="${OLLAMA_MODEL:-qwen3:8b}"

echo "============================================="
echo "  Local Medical Dictation — macOS Installer  "
echo "============================================="

if ! command -v brew >/dev/null 2>&1; then
    echo "Error: Homebrew is required. Install it from https://brew.sh and re-run."
    exit 1
fi

if ! command -v swift >/dev/null 2>&1; then
    echo "Error: Xcode Command Line Tools are required. Run: xcode-select --install"
    exit 1
fi

echo "==> Installing local AI dependencies (ollama, whisper-cpp)..."
brew list ollama >/dev/null 2>&1 || brew install ollama
brew list whisper-cpp >/dev/null 2>&1 || brew install whisper-cpp

echo "==> Starting local Ollama service..."
brew services start ollama
sleep 2

echo "==> Pulling local LLM model ($OLLAMA_MODEL)..."
ollama pull "$OLLAMA_MODEL"

echo "==> Downloading local Whisper speech model ($WHISPER_MODEL)..."
mkdir -p "$MODELS_DIR"
if [ ! -f "$MODELS_DIR/$WHISPER_MODEL" ]; then
    curl -L --fail --progress-bar -o "$MODELS_DIR/$WHISPER_MODEL" "$WHISPER_URL"
else
    echo "    Model already present at $MODELS_DIR/$WHISPER_MODEL"
fi

echo "==> Building Local Medical Dictation.app..."
chmod +x "$ROOT_DIR/scripts/build-app.sh" "$ROOT_DIR/scripts/generate-icon.swift"
"$ROOT_DIR/scripts/build-app.sh"

echo "==> Installing into /Applications..."
rm -rf "/Applications/Local Medical Dictation.app"
cp -R "$ROOT_DIR/dist/Local Medical Dictation.app" "/Applications/Local Medical Dictation.app"

echo ""
echo "Installation complete!"
echo "Launch from Spotlight ('Local Medical Dictation') or run:"
echo "  open \"/Applications/Local Medical Dictation.app\""
