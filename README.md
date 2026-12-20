# enkerli-juce

The shared C++/CMake foundation for the MTILT Suite's plugins
(Vane · Serpe · DrawnQurve · PitchFold · the Progression Studio plugin).
JUCE projects break on **settings**, not code — this repo encodes the
known-good settings once, with the reasons kept next to them, and proves
them continuously with a pathfinder plugin.

## What's here

| Piece | Purpose |
|---|---|
| [`cmake/EnkerliPlugin.cmake`](cmake/EnkerliPlugin.cmake) | The two plugin archetypes as one-call CMake functions: `enkerli_add_midi_effect_plugin` (aumi, like DrawnQurve/Serpe) and `enkerli_add_instrument_plugin` (aumu, like Vane). Platform splits (macOS/iOS/Linux), the Logic plist trap, iOS orientation/background/signing flags, JUCE resolution (installed → local → FetchContent 9.0.7) — all encoded with comments explaining each scar. |
| [`src/EnkerliWebView.h`](src/EnkerliWebView.h) | `BridgedWebView`: WebView UI served from BinaryData with the suite's JS↔C++ event contract (the Vane pattern: `emitEvent` / `emitEventIfBrowserIsVisible`). |
| [`src/MidiClipScheduler.h`](src/MidiClipScheduler.h) | Host-synced, lock-free playback of beat-positioned MIDI clips for aumi plugins: follows the host transport (tempo, loops, relocations flush hung notes), free-runs without one. |
| [`web/enkerli-bridge.js`](web/enkerli-bridge.js) | The JS side: one UI codebase across JUCE WebView / Chromium WebMIDI / WebKit no-MIDI (progressive enhancement per the suite's F7 decision). |
| [`examples/BridgePilot`](examples/BridgePilot) | The proof: a minimal aumi plugin (WebView UI → bridge → scheduler → host MIDI, ii–V–I loop). **macOS AU passes auval; AU/VST3/Standalone + iOS Standalone/AUv3 all build.** Any change to the foundation must keep it green. |
| [`TESTING.md`](TESTING.md) | The testing ladder: build matrix → auval → pluginval → real hosts on multiple physical devices, plus the catalogued traps. |

## Using it

```cmake
include(enkerli-juce/cmake/EnkerliPlugin.cmake)
enkerli_resolve_juce()

enkerli_add_midi_effect_plugin(MyPlugin
    PRODUCT_NAME "My Plugin"
    PLUGIN_CODE  Mypl            # forever — see TESTING.md
    DESCRIPTION  "…")

target_sources(MyPlugin PRIVATE Source/Plugin.cpp)
target_link_libraries(MyPlugin PRIVATE
    juce::juce_audio_utils juce::juce_gui_extra
    PUBLIC juce::juce_recommended_config_flags juce::juce_recommended_warning_flags)
```

Consume as a git submodule from plugin repos (per the suite plan).
iOS signing: `-DENKERLI_IOS_TEAM_ID=XXXXXXXXXX`.

## Installers

CI wraps the newest build of every suite piece into installers, one for the
whole MTILT Suite and one per piece (Flue, Consort, Vane FX…):

| Platform | Workflow | What you get |
|---|---|---|
| Mac | Installers (Mac), [`suite-pkg.yml`](.github/workflows/suite-pkg.yml) | A `.pkg` signed with Developer ID and notarized: AU, VST3, CLAP and apps, chosen on Installer's Customize screen. Artifacts `<piece>-mac-pkg`, the suite's `mtilt-suite-mac-pkg`. |
| Linux | Installers (Linux, Windows), [`installers-linux-windows.yml`](.github/workflows/installers-linux-windows.yml) | A `.deb` and a `.tar.gz` with `install.sh` (for your account by default, `--system` for everyone, `--uninstall`). Artifacts `<piece>-linux`. |
| Windows | the same workflow | An unsigned `setup.exe` (Windows warns until it is signed). Artifacts `<piece>-windows`. |

Artifacts need a GitHub sign-in and expire after 30 days, so
[`publish-downloads.yml`](.github/workflows/publish-downloads.yml) puts the
newest full set on the suite's own host, <https://mtilt.ca/downloads/>, under
names without a version (`mac/mtilt-suite.pkg`, `linux/flue_amd64.deb`…), with
an index page, checksums and `latest.json`, which the landing page reads.
[`tools/downloads-site`](tools/downloads-site) lays the folder out
(`python3 -I tools/downloads-site --self-test`). The upload waits on FTP
secrets; mtilt-suite's [docs/HOSTING.md](https://github.com/Enkerli/mtilt-suite/blob/main/docs/HOSTING.md)
has the plan and the steps.

Both workflows run when their tools change on main, or by hand:
`gh workflow run suite-pkg.yml -R Enkerli/enkerli-juce`. The tools behind
them ([`ci-builds`](tools/ci-builds), [`make-pkg`](tools/make-pkg),
[`make-linux`](tools/make-linux), [`make-windows`](tools/make-windows)) each
explain themselves with `--help`.

### Installing on a Mac: `pkg-install`

[`tools/pkg-install`](tools/pkg-install) picks Mac installers from the
newest successful run and installs them. It needs [`gh`](https://cli.github.com),
signed in. To get it:

```bash
mkdir -p ~/bin
gh api repos/Enkerli/enkerli-juce/contents/tools/pkg-install \
  -H 'Accept: application/vnd.github.raw' > ~/bin/pkg-install
chmod +x ~/bin/pkg-install
```

Then:

```bash
~/bin/pkg-install                    # numbered list; type numbers or names
~/bin/pkg-install flue "vane fx"     # those two, no questions
~/bin/pkg-install suite              # the whole MTILT Suite
~/bin/pkg-install --list             # what the newest run has
~/bin/pkg-install --terminal flue    # install with sudo, no Installer window
```

It downloads into a temporary folder and removes it afterwards, so Installer
never asks for access to Downloads. Packages are notarized, so nothing needs
its quarantine flag cleared. For plug-ins you built yourself, use
[`mac-install`](tools/mac-install) instead.

Every package also carries **MTILT library and uninstaller**, ticked and
first in Customize. It makes the suite library's folders in your home folder
(nothing already there is changed) and puts **Uninstall MTILT Suite** in
`/Applications/MTILT Suite`. Open that to see what is installed and move the
pieces you name to the Trash, every format of each. Finder asks for your
password for what the package put in `/Library`. Your library (takes, styles,
choices) stays unless you also type `library`, and its iCloud copy always
stays. The same script is [`tools/mac-uninstall`](tools/mac-uninstall)
(`--list`, `--all`, `--library`, `--dry-run`); it also removes what
`mac-install` put in your own `~/Library`.

### Other platforms

```bash
run=$(gh run list -R Enkerli/enkerli-juce -w "Installers (Linux, Windows)" -b main -s success -L 1 --json databaseId -q '.[0].databaseId')
gh run download "$run" -R Enkerli/enkerli-juce -n flue-linux -D flue-linux       # or mtilt-suite-linux
sudo apt install ./flue-linux/*.deb                                                # or: tar xzf … && ./install.sh
```

On Windows, download `<piece>-windows` the same way and run the `setup.exe`.

## Verify the foundation

```bash
cd examples/BridgePilot
cmake -B build && cmake --build build          # macOS AU/VST3/Standalone
auval -v aumi Bpil Enke                        # must say VALIDATION SUCCEEDED
cmake -B build-ios -G Xcode -DCMAKE_SYSTEM_NAME=iOS
xcodebuild -project build-ios/BridgePilot.xcodeproj -scheme BridgePilot_AUv3 \
  -destination "generic/platform=iOS" CODE_SIGNING_ALLOWED=NO build
```

CC0-1.0.

## Suite handoff

This repo is part of the MTILT Suite. For the whole-suite picture —
repo map, conventions (leftmost-LSB bit order, structural spelling),
build/validation ladders, and open queues — start at the suite handoff:
<https://github.com/Enkerli/mtilt-suite/blob/main/HANDOFF.md>.
