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
| Linux | Installers (Linux, Windows), [`installers-linux-windows.yml`](.github/workflows/installers-linux-windows.yml) | A `.deb` (everything, through apt) and a `.tar.gz` whose `install.sh` asks which formats (LV2, VST3, CLAP, app) and pieces, for your account or with `--system` for everyone. The tarball also runs in place, without installing. Artifacts `<piece>-linux`. |
| Windows | the same workflow | An unsigned `setup.exe` (Windows warns until it is signed) that installs for everyone or for you only (no administrator rights), with ready-made format choices (everything; VST3 and apps, no CLAP; VST3 only; plug-ins only; apps only) or piece by piece; and a portable `.zip`. Artifacts `<piece>-windows`. |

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

**Where it goes.** Installer's Destination Select page asks:
**Install for all users of this computer** puts plug-ins in
`/Library/Audio/Plug-Ins` and apps in `/Applications` (an administrator's
password); **Install for me only** puts them in `~/Library/Audio/Plug-Ins` and
`~/Applications` (no password). Hosts load both, so keep to one: a piece in
both places is two copies, and a host may show the older one.
`pkg-install --terminal` installs for everyone, `pkg-install --terminal --for-me`
for you only, and either says first when a piece is already in the other place.
[`mac-install`](tools/mac-install) (what you built yourself) uses the "for me
only" places.

Every package also carries **MTILT library and uninstaller**, ticked and
first in Customize. It makes the suite library's folders in your home folder
(nothing already there is changed) and puts **Uninstall MTILT Suite.command**
in an `MTILT Suite` folder of the Applications folder you chose. Double-click
it and it opens in Terminal: it shows what is installed in both places, then
asks what to move to the Trash. Type piece names, `all` or `library`, or, when
there is something to tidy:

- `duplicates`: for each piece installed twice, keep the newest copy (higher
  version, else the newest files);
- `gather for me` or `gather for everyone`: put each piece in one place; the
  newest copy of each format is copied there and the others go to the Trash
  (a piece can end up split, with its plug-ins in one place and its app in
  the other);
- `strays`: bundles of ours that are not pieces of the suite (BridgePilot, a
  "Test" build, an old name), listed first; then type `tests`, names or `all`.

Add `for me` or `for everyone` to a removal to take only that place's copies.
Everything goes to the Trash (Put Back brings it back); Finder asks for the
password once for what was installed for everyone. Your library (takes,
styles, choices) stays unless you type `library`, and its iCloud copy always
stays. The same script is [`tools/mac-uninstall`](tools/mac-uninstall), with
options for each of these:

```bash
u="/Applications/MTILT Suite/Uninstall MTILT Suite.command"
"$u" --list                       # what is installed, where, and what to tidy
"$u" --duplicates                 # keep the newest copy of each (asks first)
"$u" --duplicates --keep home     # keep the "for me only" copies instead
"$u" --gather home                # every piece in your home folder (system: for everyone)
"$u" --strays                     # test builds and old names: list, then ask which go
"$u" --where system flue          # remove only everyone's copy of Flue
```

An AppleScript version with windows was tried and taken out (slow); a native
app is parked in mtilt-suite's backlog.

It also finds what `mac-install` put in your own `~/Library`; on a Mac with
only that, run [`tools/mac-uninstall`](tools/mac-uninstall) from this checkout.

### Installing on Linux: `linux-install`

[`tools/linux-install`](tools/linux-install) does for Linux what
`pkg-install` does for a Mac: it picks from the newest successful run, asks
which formats, and installs for you alone unless you say `--system`.

```bash
mkdir -p ~/bin
gh api repos/Enkerli/enkerli-juce/contents/tools/linux-install \
  -H 'Accept: application/vnd.github.raw' > ~/bin/linux-install
chmod +x ~/bin/linux-install
~/bin/linux-install                            # numbered list, then the formats
~/bin/linux-install --formats clap,app flue    # Flue's CLAP and app, no questions
~/bin/linux-install --deb suite                # the whole suite's .deb through apt
~/bin/linux-install --uninstall flue           # take Flue back out
```

Each tarball also has `./uninstall.sh` ([`tools/linux-uninstall`](tools/linux-uninstall)):
it lists the suite's plug-ins and apps in every place (for you in `~/.lv2`,
`~/.vst3`, `~/.clap` and `~/.local`; for everyone in `/usr/local`; from apt in
`/usr/lib`), removes what you name, and `--duplicates` keeps the newest copy
of a piece installed more than once. `--gui` asks in windows. Uninstalling
with `install.sh --uninstall` says when the same pieces are also in the
other place.

On **Windows**, the setup.exe asks first whether to install for everyone or
for you only, says so when the suite is already installed the other way, and
each install is uninstalled from Settings, Apps, Installed apps.

Without `gh`, download `<piece>-linux` from a run's page, unpack the
tarball and run `./install.sh` (it asks), `./install.sh --help` for the
choices, or `./install.sh --gui` for the same questions in windows.

**Without installing:** unpack the tarball anywhere. Apps run in place
(`./apps/flue/Flue`); point a host's plug-in locations at the `clap`, `vst3`
or `lv2` folder. `./install.sh --check` names any library the computer lacks.

### Installing on Windows

Download `<piece>-windows` (or `mtilt-suite-windows`) from a run's page.

- **`…-setup.exe`:** asks *for everyone* (administrator rights) or *for
  me only* (none needed; plug-ins go to `%LOCALAPPDATA%\Programs\Common\VST3`
  and `…\CLAP`, which hosts search). Then pick a ready-made choice, such as
  *VST3 and standalone apps (no CLAP)*, or tick pieces and formats one by one.
  Silent: `setup.exe /VERYSILENT /CURRENTUSER /TYPE=noclap`.
- **`…-portable.zip`:** nothing to install. Apps run from `Apps\<piece>`;
  `Install plug-ins for me.cmd` copies the plug-ins to the per-user folders,
  or point a host at the zip's `VST3` and `CLAP` folders.

Until the files are signed, Windows shows "Windows protected your PC":
More info, then Run anyway.

## Verify the foundation

```bash
cd examples/BridgePilot
cmake -B build && cmake --build build          # macOS AU/VST3/Standalone
auval -v aumi Bpil Enke                        # must say VALIDATION SUCCEEDED
cmake -B build-ios -G Xcode -DCMAKE_SYSTEM_NAME=iOS
xcodebuild -project build-ios/BridgePilot.xcodeproj -scheme BridgePilot_AUv3 \
  -destination "generic/platform=iOS" CODE_SIGNING_ALLOWED=NO build
```

## Licence

This repository's own code is CC0-1.0 ([LICENSE](LICENSE)). What it builds
is another matter: plugins made with `EnkerliPlugin.cmake` contain JUCE 9,
which the suite's builds use under the AGPLv3 (JUCE also offers its own
licence), so each such build as a whole is AGPLv3, with its source public.
They also contain clap-juce-extensions and the SDKs it brings, each under its
own licence. Every installer carries a
`LICENCES.txt` with the notices those builds need, written by
[`tools/third-party/make-notices`](tools/third-party/README.md). The suite-wide
overview is at <https://mtilt.ca/doc.html?p=licences>.

## Suite handoff

This repo is part of the MTILT Suite. For the whole-suite picture —
repo map, conventions (leftmost-LSB bit order, structural spelling),
build/validation ladders, and open queues — start at the suite handoff:
<https://github.com/Enkerli/mtilt-suite/blob/main/HANDOFF.md>.
