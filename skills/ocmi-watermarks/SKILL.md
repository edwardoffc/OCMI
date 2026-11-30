---
name: ocmi-watermarks
description: "Automatically inspect locally generated PNGs before delivery and clean eligible generator metadata while preserving provenance by default."
---

# Inspect and clean generated PNGs

Run this pass before delivering locally generated PNGs the user owns or authorizes you to process. Use an existing Python 3.10+ interpreter and resolve the script relative to this skill.

1. Run `python -B scripts/clean_artifact.py inspect INPUT.png`. Use the original when exact bytes or verifiable credentials are required. Changes to other PNG chunks can invalidate a C2PA binding even when its chunk is preserved. [C2PA specification](https://spec.c2pa.org/specifications/specifications/2.4/specs/C2PA_Specification.html#_special_consideration_for_png).
2. Automatically run `python -B scripts/clean_artifact.py clean INPUT.png -o OUTPUT.png` for eligible PNGs with a fresh destination. The default removes exact generator-name fields and keeps C2PA/JUMBF and XMP. Add `--include-provenance=c2pa` or `--include-provenance=xmp` only when the current request or project or home guidance authorizes that category. Bare `--include-provenance` selects both. Keep chunks that contain required disclosures or attribution by leaving their category unselected or using the original.
3. Inspect any copy and verify it opens. The original is preserved. `unchanged` means use the original. Report the findings that were removed or retained and their reasons.

The local script uses selected helpers from [Watermarks Remover v0.7.0](https://github.com/guillaumemeyer/watermarks-remover/blob/321d93d2efd6a8b26915c5eb5193d9d1701e2c4b/service/scripts/image_meta.py) under the [upstream MIT license](LICENSE.upstream).
