# Codey Dance

<img src="docs/codey.gif" alt="Codey stepping, kicking and jumping to a beat" width="160" align="right">

A macOS menu bar app that makes Codey dance to music playing on your Mac. Codey steps, waves, and jumps to the beat, then rests and blinks when the music pauses.

Green and purple notes float beside Codey on a transparent background while the music plays. You can move the pointer over Codey without interrupting the dance, and clicks pass through to the app underneath.

**Requirements** — Apple silicon, macOS 15 or later, the ChatGPT desktop app with floating controls, and a recent Xcode or Swift toolchain with the macOS SDK.

<br clear="right">

## Build and run

```sh
git clone https://github.com/komen205/codey-dance.git
cd codey-dance
./build.sh
open "Codey Dance.app"
```

The build script runs the checks, creates the icon, compiles the Swift sources, and signs the app locally. No package downloads are required.

## Set up one Codey

1. In ChatGPT, open **Settings → Mini & Pets**. Under **My pets**, select **None**, the tile with just the chat controls. Leave Mini visible. If the controls are hidden, type `/pet` in ChatGPT to show them.
2. In Codey Dance, click **Preview dance** for a silent eight-second demo. Use **Position** to adjust the size and placement above the chat buttons.
3. Click **Start listening**, allow system audio access when macOS asks, and play music. Adjust **Dance energy** to change the size of the moves.
4. Close the setup window to keep the dancer active. Click the paw in the menu bar to reopen it, stop listening, or quit.

Codey Dance draws both the dancing and resting character. Choosing **Codex** in ChatGPT at the same time will show two pets. To switch back to the built-in pet, quit Codey Dance and select **Codex**.

## Privacy and behavior

- A private Core Audio tap processes the Mac’s output mix in memory. Other rhythmic sounds can trigger a dance. The app never saves audio, uses the microphone, captures screen pixels, or sends network requests.
- The app reads two visibility and placement settings from the local ChatGPT settings database in read-only mode. It matches those settings against floating window geometry. Hiding Mini suspends the audio tap and hides Codey.
- Codey Dance has no Accessibility requirement. It leaves ChatGPT’s files and window positions unchanged. It does not install a login item.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| Two Codeys appear | Select **None** under **Mini & Pets** in ChatGPT. Keep the floating controls visible. |
| Codey overlaps the toolbar | Open **Position**, adjust the vertical offset, or use **Reset**. |
| Preview works but Codey stays idle during music | Check **System Settings → Privacy & Security → Screen & System Audio Recording** for audio-only access. Restart listening. Rebuilding the app may require granting access again. |
| The app cannot find the floating controls | Confirm that the desktop app is running and Mini is visible. A ChatGPT update may have changed the local settings or panel geometry. |

## Development

The build checks cover beat detection at 80, 120, and 170 BPM, isolated sounds, window selection, choreography, and 540 frames of dance and idle rendering. They use synthetic audio and require no recording permission.

| Files | Purpose |
| --- | --- |
| [Music.swift](Sources/Music.swift) and [Rhythm.swift](Sources/Rhythm.swift) | Capture the audio mix and detect beats. |
| [Choreography.swift](Sources/Choreography.swift) and [Codey.swift](Sources/Codey.swift) | Time the steps and draw the articulated character. |
| [PetProbe.swift](Sources/PetProbe.swift) and [Stage.swift](Sources/Stage.swift) | Locate the floating controls and render a click-through window. |
| [Conductor.swift](Sources/Conductor.swift) | Coordinate audio, presentation, sleep, and display changes. |
| [Checks](Checks) | Run tests, generate artwork, and diagnose placement. |

To check whether the app can locate the floating controls without starting audio, run these commands from the repository root.

```sh
xcrun swiftc Sources/PetProbe.swift Checks/Locate.swift -o locate
./locate
```

## Credits

Codey Dance is an independent companion for [ChatGPT Pets](https://learn.chatgpt.com/docs/pets). The [Codey sprite sheet](https://cdn.openai.com/c6d7b0d0-3abf-40b5-9d0c-ecd2b9364692/codex-spritesheet-v4.webp) is OpenAI artwork. Audio capture uses [Apple’s Core Audio taps](https://developer.apple.com/documentation/coreaudio/capturing-system-audio-with-core-audio-taps).
