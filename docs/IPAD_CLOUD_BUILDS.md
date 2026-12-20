# Building the iPad pieces in the cloud

*Written 2026-12-14, after a `suite-build all --pull --ipad` of the suite took
34 minutes on Alex's Mac with the iPad cabled to it. The question was whether
Xcode Cloud, or something like it, could take that over — less for speed than
so that testing, later, has somewhere to happen.*

## The short answer

Yes, but through **GitHub's macOS runners and TestFlight**, not Xcode Cloud.
`.github/workflows/ipad-testflight.yml` does it for one piece (PitchFold) so
far. Without an App Store Connect key it archives unsigned and stops; with one
it should sign and upload. Only the first half has run.

## Why not Xcode Cloud

| | Xcode Cloud | GitHub macOS runners |
|---|---|---|
| Cost | 25 compute hours a month with the Developer Program; then US$49.99/mo for 100 h | Free: standard runners in public repositories are not billed, and every piece is public |
| Project | Chosen from the repository when the workflow is set up | Anything a shell can build |
| These pieces | No `.xcodeproj` in any repository — CMake writes it at build time; the DPF pieces build through `apple/build.sh` | Already compiling iOS unsigned in `build-plugin.yml` |
| Secrets | Apple-managed | Repo secrets, already used for Mac notarization in `suite-pkg.yml` |

Xcode Cloud can run a `ci_post_clone.sh` that generates a project, but it
discovers branches and schemes from the repository before that script runs.
The reports found of generated projects under Xcode Cloud (Tuist, XcodeGen)
are of that discovery failing; one is
[Apple forum thread 821480](https://developer.apple.com/forums/thread/821480),
unanswered. Making it work would mean committing a generated Xcode project per
piece and keeping it in step with CMake by hand, which is the stale-bundle trap
again in a new place.

The parked Swift line (MelGen and its twins) does commit `.xcodeproj` files and
would suit Xcode Cloud directly. Nothing here depends on that.

## What the proof of concept showed

Run [49197197776](https://github.com/Enkerli/enkerli-juce/actions/runs/49197197776),
unsigned, on `macos-latest` with Xcode 26.6: 7 minutes for PitchFold from a
cold runner, checkout to archive.

- `xcodebuild archive` on the CMake-generated project succeeds once
  `CMAKE_XCODE_GENERATE_SCHEME=ON` is passed (suite-build's `-target` build
  never needed a scheme).
- Xcode made an **application archive**: `ApplicationPath` is
  `Applications/PitchFold.app`, with the AUv3 embedded under `PlugIns/`. A
  "generic" archive is the usual way this fails, and TestFlight refuses those.
- Bundle ids are the ones already on the iPad: `com.enkerli.PitchFold` and
  `com.enkerli.PitchFold.PitchFoldAUv3`.
- Both carry `CFBundleVersion` = `0.1.1`, the plug-in's VERSION. TestFlight
  wants a build number that only climbs, so the workflow sets it to the run
  number in both before export.

Not yet observed: signing through the key, the upload, TestFlight processing,
and what happens on the iPad (next section).

## Open questions, in the order they will bite

1. **Does a TestFlight install keep the shared library?** The library lives in
   the App Group `group.com.enkerli.mtilt`. Deleting every suite app erases it.
   A TestFlight build of the same bundle id, same team, replaces the
   development build in place, which should keep the group's container — but
   nobody has tried it. Try it first with a piece whose library contents do not
   matter, or after an export.
2. **Mixing is awkward.** A piece is either a TestFlight install or a cabled
   development install at any moment; installing one replaces the other.
   Fine for the suite as a whole, but it means cabled builds stay the way to
   test an unmerged branch.
3. **TestFlight builds expire after 90 days.** Something has to run at least
   that often, or the apps stop opening.
4. **Fourteen more pieces.** The table in the workflow has one row. The JUCE
   pieces should each be one row. Consort, GloriArp, the Take Player and Twirl build through
   `apple/build.sh` and need their own step. Vane's waveguide models for
   Frankensax are private and not in CI at all.

## What Alex sets up

All once, in App Store Connect and in this repository's settings. No changes
in the fourteen plug-in repos: the workflow checks them out from here, so the
secrets live in one place.

1. **An API key with the Admin role** (Users and Access → Integrations → Team
   Keys). Admin, because creating a cloud-managed distribution certificate
   through a key is refused below it
   ([forum 698117](https://developer.apple.com/forums/thread/698117),
   [810658](https://developer.apple.com/forums/thread/810658)). The existing
   notarization key is Developer role and will not do.
2. **Three secrets in `Enkerli/enkerli-juce`**: `ASC_KEY_P8` (the .p8 text),
   `ASC_KEY_ID`, `ASC_ISSUER_ID`.
3. **An app record per piece** (Apps → + → New App) for each bundle id, e.g.
   `com.enkerli.PitchFold`. The bundle ids are probably already registered,
   since development signing registered them; if one is not, the first signed
   run registers it. The record needs a name, a primary language and an SKU;
   none of it is public until something is submitted for review, which
   internal TestFlight does not do.
4. **An internal testing group** in TestFlight with Alex in it. Internal
   testers (up to 100, members of the team) get builds without Apple's review.
   `testFlightInternalTestingOnly` is set, so these builds cannot be sent to
   external testers by mistake.
5. Then run the workflow from the Actions tab, or
   `gh workflow run ipad-testflight.yml -R Enkerli/enkerli-juce -f pieces=PitchFold`.

## Sources

- [Xcode Cloud pricing](https://developer.apple.com/xcode-cloud/get-started)
- [GitHub Actions billing: standard runners free for public repositories](https://docs.github.com/en/billing/managing-billing-for-github-actions/about-billing-for-github-actions)
