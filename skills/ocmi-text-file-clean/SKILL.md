---
name: ocmi-text-file-clean
description: "Clean stray invisible Unicode in generated user-facing prose before delivery. Use for prose or selected prose spans in mixed artifacts."
---

# Clean user-facing text

Apply the local Unicode pass to generated prose in UTF-8 plain-text drafts. For Markdown, HTML, or other mixed artifacts, select prose spans before the pass and reinsert only the verified changed spans. Preserve code, commands, identifiers, links, quotations, disclosures and deliberate typography. Follow any user request to preserve exact text.

With an existing Python 3.10+ interpreter, resolve the script relative to this skill and run `python -B scripts/clean_prose.py DRAFT.txt -o CLEAN.txt`. Use a fresh output path. The pass removes stray zero-width spaces and embedded BOM characters between Latin or Cyrillic letters. It preserves other characters, original line endings and the initial BOM. `unchanged` means use the original. `--inspect` in place of `-o CLEAN.txt` shows a broader inventory of Unicode findings for review.

Review the changed spans before delivering. A clean pass verifies this Unicode rule only. Text meaning, facts and style stay as generated unless the user separately requests editing. Deliver the prepared prose with its required disclosures.

Based on [clean-user-facing-text v0.7.0](https://github.com/guillaumemeyer/watermarks-remover/tree/321d93d2efd6a8b26915c5eb5193d9d1701e2c4b/skills/clean-user-facing-text). The vendored `scripts/text_unicode.py` uses the [upstream MIT license](LICENSE.upstream).
