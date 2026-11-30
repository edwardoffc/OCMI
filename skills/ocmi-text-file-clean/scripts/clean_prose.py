"""Conservative cleanup of selected UTF-8 prose using the upstream Unicode engine."""

import argparse
import json
import os
import re
from pathlib import Path
from tempfile import NamedTemporaryFile

from text_unicode import clean_text, inspect_text


LETTER = r"[A-Za-z\u00c0-\u00d6\u00d8-\u00f6\u00f8-\u024f\u0400-\u0481\u048a-\u052f]"
WORD_ARTIFACT = re.compile(rf"(?<={LETTER})[\u200b\ufeff]+(?={LETTER})")
BINARY_CONTROL = re.compile(r"[\x00-\x08\x0b\x0c\x0e-\x1f]")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path, help="UTF-8 .txt containing only the selected prose")
    action = parser.add_mutually_exclusive_group(required=True)
    action.add_argument("--inspect", action="store_true")
    action.add_argument("-o", "--output", type=Path, help="New .txt file for changed prose")
    args = parser.parse_args()
    if args.input.suffix.lower() != ".txt" or (
        args.output and args.output.suffix.lower() != ".txt"
    ):
        parser.error("input and output must use the .txt extension")

    try:
        text = args.input.read_bytes().decode("utf-8")
        if BINARY_CONTROL.search(text):
            raise ValueError("input contains binary control characters")
        if args.inspect:
            print(json.dumps(inspect_text(text).to_dict()))
            return

        def clean_match(match):
            return clean_text(match[0], normalize_spaces=False)[0]

        cleaned, matches = WORD_ARTIFACT.subn(clean_match, text)
        if cleaned == text:
            print(json.dumps({"status": "unchanged"}))
            return

        temporary = None
        try:
            with NamedTemporaryFile(dir=args.output.parent, delete=False) as staged:
                temporary = Path(staged.name)
                staged.write(cleaned.encode("utf-8"))
            if os.name == "nt":
                temporary.rename(args.output)
            else:
                os.link(temporary, args.output)
        finally:
            if temporary is not None:
                temporary.unlink(missing_ok=True)
        print(json.dumps({"status": "written", "changed_spans": matches}))
    except (OSError, ValueError) as error:
        parser.exit(2, f"{parser.prog}: {error}\n")


if __name__ == "__main__":
    main()
