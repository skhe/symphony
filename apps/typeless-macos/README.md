# Typeless macOS App (MVP)

This folder contains a minimal macOS app that keeps the core Typeless voice-to-text flow:

1. capture microphone audio,
2. transcribe speech in real time,
3. display transcript text.

## Requirements

- macOS 13+
- Xcode 15+ (recommended)
- Microphone and Speech Recognition permissions enabled for the app

## Run in Xcode

1. Open Xcode.
2. Choose `File -> Open...` and select this folder (`apps/typeless-macos`).
3. In target settings, ensure app privacy usage descriptions exist:
   - `NSMicrophoneUsageDescription`: e.g. `Microphone access is required for speech transcription.`
   - `NSSpeechRecognitionUsageDescription`: e.g. `Speech recognition is required to convert voice to text.`
4. Build and run `TypelessMacOSApp` on My Mac.
5. In the app window:
   - click `Start Recording` (or press `Command+Shift+R`),
   - speak into the microphone,
   - click `Stop Recording` to end capture,
   - read transcript in the text panel.

## Notes

- The current prototype uses locale `en-US` in `TranscriptionViewModel.swift`.
- For Chinese transcription, replace locale with `zh-CN` or make it configurable.
- If permissions were previously denied, reset permissions in macOS Settings and relaunch.
