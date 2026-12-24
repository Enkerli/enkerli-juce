# Third-party notices for the installers

Every installer (make-pkg, make-linux, make-windows) carries one `LICENCES.txt`:
the licence of each piece's own code, then every piece of other people's code
its builds contain, with the notice and licence text each one asks to travel
with it. `make-notices` writes it from the lists here.

| File | What it holds | When to change it |
|---|---|---|
| `pieces.tsv` | Each piece: repository, own licence, which groups of third-party code it carries | A piece is added to the installers (`tools/ci-builds`), or changes framework or licence |
| `components.tsv` | The third-party code in each group, with its notice file | A build starts or stops fetching something, or pins another version |
| `texts/juce/` | JUCE's vendored code in the modules the suite links, from JUCE's own SPDX list | Run `collect-juce` whenever `cmake/EnkerliPlugin.cmake` fetches another JUCE |
| `texts/other/` | The other notices and licence texts, copied from each project at the version the builds use | With `components.tsv` |
| `juce-terms.txt` | Which of JUCE's two licences covers the JUCE-built pieces | Once that is settled, and if it changes |

```bash
tools/third-party/make-notices /tmp/LICENCES.txt              # every piece
tools/third-party/make-notices /tmp/LICENCES.txt Flue Twirl   # only those
tools/third-party/collect-juce                                # after a JUCE update
```

`make-notices` stops when `texts/juce/` was collected for another JUCE than the
one the builds fetch, so the file never describes a JUCE the builds don't use.

The suite-wide overview, with the public-domain and CC0 material the pieces
use, is `docs/LICENCES.md` in mtilt-suite (on the site:
https://mtilt.ca/doc.html?p=licences). Neither is legal advice.
