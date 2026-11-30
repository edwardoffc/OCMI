"""Inspect PNG generator metadata or create a separate cleaned PNG."""

import argparse
import json
import os
import struct
import zlib
from pathlib import Path
from tempfile import NamedTemporaryFile

from png_metadata import (
    PNG_SIG,
    PngTextBudgetExceeded,
    _generator_product_hits,
    _png_text_entries,
)


PROVENANCE_MARKERS = (
    "c2pa",
    "contentcredentials",
    "trainedalgorithmicmedia",
    "algorithmicmedia",
)
PROVENANCE_TYPES = ("c2pa", "xmp")
RETAIN_REASONS = {
    "c2pa": "C2PA/JUMBF requires explicit provenance selection",
    "xmp": "XMP provenance requires explicit provenance selection",
    "other-xmp": "XMP packet without a recognized provenance marker",
    "ambiguous-generator": "generator name appears in a value with other text",
}


def classify_metadata(kind, payload):
    if kind in (b"caBX", b"juMB", b"jumb"):
        return "c2pa", ["possible C2PA/JUMBF container"]
    if kind not in (b"tEXt", b"zTXt", b"iTXt"):
        return None, []

    entries = _png_text_entries(bytes(payload), kind)
    for key, value in entries:
        if key.lower() == "xml:com.adobe.xmp":
            if any(marker in value.lower() for marker in PROVENANCE_MARKERS):
                return "xmp", ["XMP provenance marker"]
            return "other-xmp", ["XMP packet"]

    signals = _generator_product_hits(entries)
    if not signals:
        return None, []
    exact_fields = {f"{key.strip()}={value.strip()}".casefold() for key, value in entries}
    if any(signal.casefold() in exact_fields for signal in signals):
        return "generator", signals
    return "ambiguous-generator", signals


def inspect_png(data, include_provenance):
    if not data.startswith(PNG_SIG):
        raise ValueError("input is not a PNG")

    view = memoryview(data)
    position = len(PNG_SIG)
    findings = []
    kept = [PNG_SIG]
    image_data = False
    while position + 12 <= len(data):
        size, kind = struct.unpack_from(">I4s", data, position)
        start = position + 8
        end = start + size
        if end + 4 > len(data):
            raise ValueError("truncated PNG chunk")
        if position == len(PNG_SIG):
            if kind != b"IHDR" or size != 13:
                raise ValueError("invalid PNG header")
        elif kind == b"IHDR":
            raise ValueError("duplicate PNG header")

        payload = view[start:end]
        expected_crc = struct.unpack_from(">I", data, end)[0]
        if zlib.crc32(payload, zlib.crc32(kind)) != expected_crc:
            raise ValueError("invalid PNG chunk CRC")

        if kind == b"IDAT":
            image_data = True
        category, signals = classify_metadata(kind, payload)
        remove = category == "generator" or category in include_provenance
        if category is not None:
            if category == "generator":
                reason = "generator field contains an exact known generator name"
            elif remove:
                reason = "explicit provenance selection"
            else:
                reason = RETAIN_REASONS[category]
            findings.append({
                "chunk": kind.decode("ascii"),
                "category": category,
                "signals": signals,
                "action": "remove" if remove else "retain",
                "reason": reason,
            })
        if not remove:
            kept.append(view[position : end + 4])
        position = end + 4

        if kind == b"IEND" and size == 0 and image_data and position == len(data):
            return findings, kept
        if kind == b"IEND":
            break
    raise ValueError("invalid PNG ending or missing image data")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("operation", choices=("inspect", "clean"))
    parser.add_argument("input", type=Path)
    parser.add_argument("-o", "--output", type=Path, help="New PNG for the cleaned copy")
    parser.add_argument(
        "--include-provenance",
        nargs="?",
        const="all",
        choices=(*PROVENANCE_TYPES, "all"),
        action="append",
        default=[],
        help="With clean only, include selected C2PA/JUMBF or marked XMP; omit the value to include both",
    )
    args = parser.parse_args()
    if (args.operation == "clean") != bool(args.output):
        parser.error("clean requires an output path and inspect takes input only")
    if args.operation == "inspect" and args.include_provenance:
        parser.error("--include-provenance is available only with clean")
    if args.input.suffix.lower() != ".png" or (
        args.output and args.output.suffix.lower() != ".png"
    ):
        parser.error("only .png input and output are supported")

    try:
        selected = PROVENANCE_TYPES if "all" in args.include_provenance else args.include_provenance
        findings, kept = inspect_png(args.input.read_bytes(), selected)
        if args.operation == "inspect":
            print(json.dumps({"status": "inspected", "findings": findings}))
            return

        removed = [finding for finding in findings if finding["action"] == "remove"]
        retained = [finding for finding in findings if finding["action"] == "retain"]
        status = "unchanged"
        if removed:
            temporary = None
            try:
                with NamedTemporaryFile(dir=args.output.parent, delete=False) as staged:
                    temporary = Path(staged.name)
                    staged.writelines(kept)
                if os.name == "nt":
                    temporary.rename(args.output)
                else:
                    os.link(temporary, args.output)
            finally:
                if temporary is not None:
                    temporary.unlink(missing_ok=True)
            status = "written"
        print(json.dumps({"status": status, "removed": removed, "retained": retained}))
    except (OSError, ValueError, PngTextBudgetExceeded) as error:
        parser.exit(2, f"{parser.prog}: {error}\n")


if __name__ == "__main__":
    main()
