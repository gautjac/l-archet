# L'Archet

*Un instrument qu'on joue en dessinant.* — An instrument you play by drawing.

L'Archet (the bow) turns an iPad and an **Apple Pencil Pro** into an expressive synthesizer.
Draw across the full-screen canvas and the sound is synthesized live, in your hand: the
strokes glow and pulse with the note, and the Pencil buzzes back like a real string under
the bow.

## How you play

- **Draw to play.** Horizontal position picks a note (quantized to the chosen key + scale),
  pressure sets the volume, and Pencil **tilt/altitude** opens or closes the timbre's filter
  — lay the Pencil flat for a darker tone, hold it upright for a bright one.
- **Roll the barrel.** Apple Pencil Pro's **barrel roll** (`UITouch.rollAngle`) sweeps a
  vibrato and morphs the wavetable spectrum, so a twist of the wrist makes the note sing.
- **Squeeze to switch voice.** The Pencil Pro **squeeze** (`UIPencilInteraction`) cycles
  through the four *voix* and gives a confirming haptic tock.
- **Hover to preview.** Hold the Pencil just above the glass and the note under it is
  previewed in the read-out before you ever touch down.
- **Haptics through the Pencil.** Core Haptics fires a struck "pluck" on note-on and a
  continuous buzz whose body tracks pressure and whose bite tracks tilt while you draw.

Works with a finger too (it degrades gracefully — fixed amplitude, no tilt/roll/haptics) but
shines with Apple Pencil Pro.

## Voix (instruments)

**Corde** (bowed string), **Verre** (glass harmonica), **Anche** (reed), **Cloche** (bell) —
each a distinct additive/wavetable recipe with its own spectrum, envelope and filter
character. Pick a **key**, a **scale** (Major, Minor, Dorian, Pentatonic, Blues, Lydian), an
octave **range**, and a **Bourdon** (drone) hold.

## Under the hood

- **AVAudioEngine** with an `AVAudioSourceNode` rendering everything from a lock-free control
  block the UI updates as the Pencil moves. A gliding active voice follows the live stroke;
  a pool of release-tail voices lets lifted notes ring out without clicks. A reverb tail adds
  a touch of luthier-room air.
- **PencilKit/UIKit** input via a custom `UIView` that reads full `UITouch` data (force,
  altitude, azimuth, roll) at coalesced-touch resolution, hosts `UIPencilInteraction` for
  squeeze, and previews hover via `UIHoverGestureRecognizer`.
- **Core Haptics** for the through-Pencil buzz.
- On-device, no network, no AI. French-first (Québécois), English where natural.

## Design

A luthier's bench at dusk — deep walnut and rosewood, warm varnished spruce, and a single
resonant accent: the **rosin amber** of a string catching light. The app icon is a glowing
bow with sound-ripples lifting off the hair.

## Build

```sh
cd ~/Claude/apps/l-archet
xcodegen generate
xcodebuild -project LArchet.xcodeproj -scheme LArchet \
  -destination 'generic/platform=iOS Simulator' build CODE_SIGNING_ALLOWED=NO
```

Regenerate the app icon with `swift scripts/make-icon.swift`.

## Caveats

The **squeeze**, **barrel roll**, and **Pencil haptics** require a physical Apple Pencil Pro
paired with an iPad — the Simulator cannot exercise them. On the Simulator (and finger-only
hardware) the app runs and sounds, but those Pencil-Pro flourishes are inert by design.

---

© 2026 Jacques Gautreau
