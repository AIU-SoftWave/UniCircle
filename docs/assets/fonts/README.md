# Shipped fonts

The three families the report (#65) and the deck (#66) are set in. Every file is a
static TTF from the family's official source, and every family ships its own
`OFL.txt`. All three licences are the **SIL Open Font License 1.1** (checked by
reading each `OFL.txt`; each contains the "SIL Open Font License, Version 1.1"
heading and preamble).

Load them by relative path (`@font-face { src: url("../fonts/archivo/Archivo-Regular.ttf") }`)
or register them with fontconfig/matplotlib; never from a CDN.

## Source Serif 4 (reading family)

- Source: <https://github.com/adobe-fonts/source-serif/releases/tag/4.005R>
  (`source-serif-4.005_Desktop.zip`, path `source-serif-4.005_Desktop/TTF/`)
- Version: 4.005
- Licence: SIL Open Font License 1.1 (`source-serif-4/OFL.txt`, from the release's `LICENSE.md`)

| File | SHA-256 |
| :--- | :--- |
| `source-serif-4/SourceSerif4-Regular.ttf` | `e5a4ee6a3d87bb9024796be390c6771e2a0eb1883dae25effaf57ca01668e24b` |
| `source-serif-4/SourceSerif4-It.ttf` | `9d2950a8f1da66e21502c35d646a1d2148e79f9ea43fd2158cf02f5232e7f430` |
| `source-serif-4/SourceSerif4-Semibold.ttf` | `36db62940cb5728b12b1802476dc7fcf4c6c519a7bdd476ba23a4e555fc4655f` |
| `source-serif-4/OFL.txt` | `75784a295293a8992f5a8d99210566e0064a012e6dab6731305e3787f15896c7` |

## Archivo (display and label family)

- Source: <https://github.com/Omnibus-Type/Archivo> at commit
  `211127690e8ff106c36c935f7e5e697114cff103`, path `fonts/ttf/`
  (raw file example: `https://raw.githubusercontent.com/Omnibus-Type/Archivo/211127690e8ff106c36c935f7e5e697114cff103/fonts/ttf/Archivo-Regular.ttf`)
- Version: 2.001 (from the font `name` table, "Version 2.001; ttfautohint (v1.8.3)")
- Licence: SIL Open Font License 1.1 (`archivo/OFL.txt`, from the repository root)

| File | SHA-256 |
| :--- | :--- |
| `archivo/Archivo-Regular.ttf` | `59fbfd8a9bb41301bfe950e7b097fd42d52af224a07761e2c1b2c959a4c9cf9a` |
| `archivo/Archivo-Medium.ttf` | `6d42123d7954e72600b2e29284a9c8c95cddb4372b21cd3d2a5e8cd4f231f36b` |
| `archivo/Archivo-SemiBold.ttf` | `6598b6ed816158767a7633bdfb01d78daf54cab4cd4d9d3cc0cfd995f4723083` |
| `archivo/OFL.txt` | `108b4e57c9c796d3d38d0428ca7ee39de47ad93187302718d9b2d8864b9b716b` |

## IBM Plex Mono (numbers and tags family)

- Source: <https://github.com/IBM/plex/releases/tag/%40ibm%2Fplex-mono%402.5.0>
  (`ibm-plex-mono.zip`, path `ibm-plex-mono/fonts/complete/ttf/`)
- Version: 2.005 in the font `name` table, shipped in the `@ibm/plex-mono@2.5.0` release
- Licence: SIL Open Font License 1.1 (`ibm-plex-mono/OFL.txt`, from the release's `license.txt`)

| File | SHA-256 |
| :--- | :--- |
| `ibm-plex-mono/IBMPlexMono-Regular.ttf` | `7c6fbddca4b700be918f5f6183d9bd4464fa427fe435f0b480d77fe2bb8c5a43` |
| `ibm-plex-mono/IBMPlexMono-Medium.ttf` | `98fbd727aae340b236955879dabed4d991aac9e8e90b3b2a67ce4a59221cc97c` |
| `ibm-plex-mono/OFL.txt` | `91c25c350d3cac39da2736d74f7ba37ef648f5237a4e330a240615bc8d8c4360` |

Verify any file with `sha256sum docs/assets/fonts/<family>/<file>`.
