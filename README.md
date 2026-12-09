<p align="center"><b>English</b> · <a href="README.ru.md">Русский</a> · <a href="https://github.com/Inhum/voica-win/blob/main/README.md">Windows version →</a> · <a href="https://voica.ru/en/">voica.ru</a></p>

<p align="center">
  <img src="docs/icon.png" width="128" alt="Voica icon">
</p>

<h1 align="center">Voica</h1>

<p align="center">
  A macOS menu-bar app for voice dictation <b>with punctuation</b> —
  via <a href="https://groq.com">Groq</a> Whisper (<code>whisper-large-v3-turbo</code>)
  or fully offline with a local model (GigaAM v3).
</p>

<p align="center">
  <img src="https://img.shields.io/badge/platform-macOS%2013%2B-black" alt="macOS 13+">
  <img src="https://img.shields.io/badge/chip-Apple%20Silicon-black" alt="Apple Silicon">
  <img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT license">
  <img src="https://img.shields.io/badge/built%20with-Swift-orange" alt="Swift">
  <a href="https://deepwiki.com/Inhum/voica"><img src="https://deepwiki.com/badge.svg" alt="Ask DeepWiki"></a>
  <a href="https://boosty.to/voica"><img src="https://img.shields.io/badge/Boosty-support-F05A2C?logo=boosty&logoColor=white" alt="Support on Boosty"></a>
</p>

---

Built-in dictation on macOS/iOS doesn't add punctuation — no periods, commas, or question
marks. Voica does: dictate by a hotkey and get clean, punctuated text inserted right where
you're typing, transcribed via [Groq](https://groq.com) Whisper (`whisper-large-v3-turbo`),
which is fast and cheap — or **fully offline** with a local on-device model (Sber's GigaAM v3,
excellent for Russian), no internet or API key required.

## Support the project

Voica is free and stays free — every feature, no subscription. If it saves you time, you can
back the work on [Boosty](https://boosty.to/voica): the road to 1.0 and the
[Windows version](https://github.com/Inhum/voica-win).

## Features

- **Hotkey dictation** — push-to-talk (hold) or toggle (press to start / stop). In toggle mode a
  **double tap starts** the recording (a single press stops it) so you never start one by
  accident — switchable in Settings.
- **A recording bar** at the bottom of the screen while dictation runs: a live waveform plus
  cancel and stop buttons, turning into “Recognizing…” until the text is ready. Cancel drops the
  recording without sending it anywhere. Prefer it out of the way? Turn it off and the menu-bar
  icon takes over.
- **Local offline engine (optional)** — switch Settings → General to *Local (offline)* and
  dictation runs entirely on your Mac via Core ML on the Apple Neural Engine (Sber's
  [GigaAM v3](https://github.com/salute-developers/GigaAM) model, MIT, punctuation out of
  the box, excellent Russian; the Core ML conversion is ours and is published as
  [inhum/gigaam-v3-coreml](https://huggingface.co/inhum/gigaam-v3-coreml)). One-time ~400 MB
  model download with a progress bar; the model
  can be cancelled while it runs, and deleted in Settings → Data — with a question telling you
  how much space it frees. If the cloud is unreachable and the model is installed, Voica
  recognizes locally instead (with a notification). There is no fallback the other way:
  **once you pick *Local (offline)*, no audio goes to the cloud under any circumstances.**
  With no model, dictation does not start — Voica says what is missing and where to fix it.
  Trade-offs: Latin words can come out as a mix of alphabets (`Dпсик` instead of `DeepSeek`) —
  that is what the vocabulary fixes, see below. The recognition hint stays cloud-only.
- Recognized text is **inserted into the active field** by default or shown in an editable
  window. Starting with 0.10.0, turn off **Keep dictated text on the clipboard** in Dictation
  settings to restore the previous clipboard after insertion. The setting is on by default.
  With it off, click **Copy** in the result window to copy the text. Plain text, formatted text,
  images, and Finder files were verified on macOS. Reading a Word table can time out. Excel may
  paste only the calculated value of a formula after clipboard restoration.
- **History** of all transcriptions (SQLite): review, re-copy, play back the audio, delete
  (one entry or a batch selected with Cmd/Shift), and export the whole history to
  Markdown / CSV / JSON.
- **Search in History** (Cmd+F) — searches the finished text *and* what recognition heard
  before any fixing. You remember what you said, not what it was turned into: dictate
  "клодкод" and you will find it by that as well as by `Claude Code`. Matches are highlighted
  and counted.
- **Audio retention** with auto-cleanup (default 30 days, configurable; text history is kept).
- **Cloud recognition model & language** (Settings → Dictation): Turbo (faster) or Large v3
  (more accurate); language auto-detects by default (great for mixed speech) or can be forced to
  Russian/English for short phrases. The local engine is Russian-only.
- **Vocabulary** — list the terms recognition mangles (names, jargon, anglicisms). It works in
  three layers:
  - **Rules, right on your Mac.** Garbled spellings are pulled back to the ones you listed —
    no key, no internet, both engines. This is what makes the local engine genuinely
    self-contained. On by default; the checkbox sits right above the AI switch.
  - **A recognition hint** — cloud only: the list goes to Whisper and biases what it hears.
    Soft limit ~800 characters (the model only reads the last ~224 tokens; a live counter in
    Settings shows the budget), so keep the terms that matter at the end of the list.
  - **An AI pass** (Groq LLM), optional — handles what rules cannot: grammatical case and
    badly garbled terms. Needs the key and internet; if the request fails you keep the text
    the rules produced, so it never makes things worse.
- **Text clean-up** (Settings → Dictation, the *Text clean-up* section; all on by default, each
  switchable on its own):
  - **Filler sounds** — drawn-out "uh", "um", "hmm" are removed. The rule looks at the *shape* of
    the word rather than a list of spellings, so it catches forms nobody listed. A real word that
    was merely drawn out is straightened rather than dropped. Single-letter conjunctions and
    prepositions are never touched. Turn it off if you transcribe speech verbatim.
  - **Quotes** — straight quotes become proper guillemets based on where they sit, the space
    after a colon comes back, and a quote left without its pair is removed. English text is
    left alone.
- **Works behind a proxy** — if your network only lets you out through a proxy, Voica uses the
  system settings the way Safari does; macOS keeps the proxy password and asks for it itself, so
  there is nothing to type into Voica. The *Network* tab shows which route requests take, and
  lets you go straight out if a configured proxy is in the way instead.
- **Localized UI** — English and Russian, follows the system language.
- **Update checks** — optionally checks GitHub for a newer version on launch and points you to
  the release page. Never downloads or installs anything by itself; can be turned off.
- API key stored in a **protected file** (`0600`, readable only by you) — never in the repo.
- **Privacy-friendly**: everything stays on your Mac. Audio goes only to Groq for transcription —
  or nowhere at all with the local engine; the only other network call is the optional,
  anonymous update check to GitHub.

## Screenshots

<p align="center">
  <img src="docs/history.png" width="100%" alt="History with search — showing what was said before fixing">
</p>

<p align="center">
  <img src="docs/settings-general.png" width="49%" alt="Settings — General">
  <img src="docs/settings-dictation.png" width="49%" alt="Settings — Dictation">
  <img src="docs/settings-vocabulary.png" width="49%" alt="Settings — Vocabulary">
  <img src="docs/settings-data.png" width="49%" alt="Settings — Data">
  <img src="docs/settings-network.png" width="49%" alt="Settings — Network">
  <img src="docs/settings-about.png" width="49%" alt="Settings — About">
</p>

## Install

**Requirements: a Mac with Apple Silicon (M1 or newer) and macOS 13 Ventura or later.**
Intel Macs are not supported — the app is built for `arm64` only, and the offline engine runs
on the Neural Engine, which Intel Macs don't have. On an Intel Mac macOS refuses to launch the
app, and updating macOS does not help.

1. Download `Voica-<version>.dmg` from [Releases](https://github.com/Inhum/voica/releases)
   (or build from source — see below).
2. Open the `.dmg` and drag **Voica** to **Applications**.
3. The app isn't notarized, so the first launch is blocked with **“Voica” Not Opened**
   (or *cannot be checked for malware*). Click **Done** (not “Move to Bin”), then open
   System Settings → **Privacy & Security**, scroll to the Security section, and click
   **Open Anyway** next to the Voica message; confirm once more. After that it opens normally.
   Alternatively, run once in Terminal: `xattr -dr com.apple.quarantine /Applications/Voica.app`.

## First run & permissions

On first use macOS asks for two permissions:

- **Microphone** — to record (prompted on your first dictation).
- **Accessibility** — for the global hotkey:
  System Settings → Privacy & Security → **Accessibility** → enable Voica.

Then the Settings window opens — paste your **Groq API key** (`gsk_…`), click **Test**,
then **Save**. Get a key at [console.groq.com/keys](https://console.groq.com/keys).
Don't want a key or the cloud? Choose **Local (offline)** in Settings → General instead —
Voica downloads the model (~400 MB, once) and no key is needed at all.

## Usage

- **Push-to-talk** (default): hold Right ⌥ Option, speak, release — text arrives in ~a second.
- **Toggle**: one press of the chosen key starts, another stops.
- Or click **Dictate** in the menu (manual start/stop, no hotkey needed).

While a dictation runs, a bar appears at the bottom of the screen — a live waveform with a
cancel and a stop button — and switches to “Recognizing…” until the text lands. If you turn the
bar off, the menu-bar icon takes the job instead: pulsing red while recording, blue while
recognizing.

## Settings

Organized into tabs (like the system Settings app): **General** — speech engine
(Cloud / Local), API key (with a Test button), update check, reset to defaults;
**Dictation** — mode (push-to-talk / toggle), hotkey, double-tap to start, the recording bar,
output, and the cloud recognition model (Turbo / Large v3) and language
(auto / Russian / English); **Vocabulary** — your terms
with a live budget counter, the AI correction toggle (with a model availability check),
and an AI-model picker (recommended-automatic or a specific model from your live list);
**Data** — audio storage, retention, local model deletion, and **Delete all data**
(guarded by a random phrase).

## Where data is stored

```
~/Library/Application Support/com.ushakov.voica/history.sqlite   # history
~/Library/Application Support/com.ushakov.voica/audio/           # audio recordings
~/Library/Application Support/com.ushakov.voica/credentials      # API key (0600)
~/Library/Application Support/com.ushakov.voica/models/          # local model (if downloaded)
~/Library/Preferences/com.ushakov.voica.plist                    # settings
```

Full wipe: Settings → **Delete all data** (confirmed by typing a random phrase). The model is
removed separately: Settings → **Data** → *Delete model*.

⚠️ **Deleting the app itself leaves these files alone** — they live outside the bundle and
survive both removal and reinstallation. That is deliberate: otherwise reinstalling would cost
you another ~400 MB download and your whole history. If you want everything gone, do it **before**
you delete the app — or remove `~/Library/Application Support/com.ushakov.voica/` and the
preferences file by hand.

## Bring your own Groq key

The key is only needed for the **cloud** engine (and for AI term correction); the local
engine works without one. Voica uses **your own** Groq API key (BYO-key) — the app never
ships or shares anyone's key.
Each user gets a free key at [console.groq.com](https://console.groq.com); usage is subject
to [Groq's Terms of Use](https://groq.com/terms-of-use). Free-tier limits (whisper-large-v3-turbo):
20 req/min, 2000/day, 7200 audio-seconds/hour — far more than dictation needs.

**If you enable AI term correction** (Settings → Vocabulary), Voica also calls a Groq chat
model. By default it picks the best available one automatically from your live model list, so
if Groq ever removes or renames a model the app self-heals — no update needed. You can also
pick a specific model. Some Groq organizations block chat models by default — if the status
shows *blocked*, allow the chosen model at console.groq.com → Settings → Limits. Otherwise the
correction silently falls back to the raw transcription (fail-open by design).

## Build from source

Only Command Line Tools are required (`xcode-select --install`); full Xcode is not needed.

```bash
./scripts/make-cert.sh       # once: local self-signed cert for a stable signature
./scripts/build.sh           # builds build/Voica.app (release)
./scripts/run.sh             # build + run with logs in the terminal
./scripts/package.sh         # builds build/Voica-<version>.dmg
./build/Voica.app/Contents/MacOS/Voica --test-all   # self-test
```

`make-cert.sh` creates a self-signed signing certificate in your keychain. Without it the
build is signed ad-hoc, and the Accessibility permission gets lost on every update (macOS
can't stably identify an ad-hoc app). With the certificate it persists. See
[docs/ROADMAP.md](docs/ROADMAP.md) for distribution, auto-update, and cross-platform notes.

## Contributing

Issues and pull requests are welcome — see [CONTRIBUTING.md](CONTRIBUTING.md). This is a
spare-time project, so responses may be slow and not every feature request will be accepted.

## Acknowledgements

Voica was built largely with [Claude Code](https://claude.com/claude-code), Anthropic's
agentic coding tool, as an AI pair-programmer.

## License

[MIT](LICENSE) © 2026 Ivan Ushakov

The bundled local recognition model (Sber's GigaAM v3) is redistributed under its own MIT
license — see [THIRD-PARTY-LICENSES.md](THIRD-PARTY-LICENSES.md). Its Core ML conversion, made
for Voica, is published separately: [inhum/gigaam-v3-coreml](https://huggingface.co/inhum/gigaam-v3-coreml).
