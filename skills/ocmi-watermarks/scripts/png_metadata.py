"""Selected PNG metadata helpers from guillaumemeyer/watermarks-remover v0.7.0.

Source: https://github.com/guillaumemeyer/watermarks-remover/blob/321d93d2efd6a8b26915c5eb5193d9d1701e2c4b/service/scripts/image_meta.py
Copyright (c) 2026 Guillaume Meyer and contributors. See ../LICENSE.upstream.
"""

import zlib


PNG_SIG = b"\x89PNG\r\n\x1a\n"


AI_GENERATOR_PRODUCTS = (
    b"ChatGPT",
    b"DALL-E",
    b"Midjourney",
    b"Stable Diffusion",
    b"SDXL",
    b"FLUX",
    b"DreamStudio",
    b"Leonardo AI",
    b"Leonardo.Ai",
    b"Craiyon",
    b"NovelAI",
    b"Ideogram",
    b"TensorArt",
    b"Recraft",
    b"Clipdrop",
    b"DeepAI",
    b"NightCafe",
    b"Bing Image Creator",
    b"Adobe Firefly",
    b"Firefly",
    b"Gemini",
    b"Imagen",
    b"Grok",
    b"Sora",
    b"Veo",
    b"Kling",
    b"Runway",
    b"Luma",
    b"Qwen",
    b"GPT-4",
    b"GPT-5",
)


_GENERATOR_TEXT_KEYS = ("software", "creator", "parameters")


MAX_PNG_TEXT_DECOMPRESSED_BYTES = 1 << 20


class PngTextBudgetExceeded(Exception):
    """Decompressed PNG zTXt/iTXt exceeded MAX_PNG_TEXT_DECOMPRESSED_BYTES."""


def _zlib_decompress_bounded(data: bytes) -> bytes:
    """Inflate zlib data, refusing output larger than the PNG-text budget.

    ``zlib.decompress`` has no output cap. A crafted zTXt/iTXt chunk of a
    few hundred KB can expand to hundreds of MB (then several more copies
    in the marker scan). ``decompressobj.decompress(..., max_length=)``
    stops before that allocation; callers treat ``PngTextBudgetExceeded``
    as a refused bomb, distinct from a corrupt stream (``zlib.error``).
    """
    limit = MAX_PNG_TEXT_DECOMPRESSED_BYTES
    dec = zlib.decompressobj()
    out = dec.decompress(data, max_length=limit)
    if not dec.eof and len(out) >= limit:
        raise PngTextBudgetExceeded(f"PNG text decompressed size exceeds cap ({limit} bytes)")
    extra = dec.flush()
    if extra:
        if len(out) + len(extra) > limit:
            raise PngTextBudgetExceeded(f"PNG text decompressed size exceeds cap ({limit} bytes)")
        out += extra
    return out


def _png_text_entries(payload: bytes, ctype: bytes) -> list[tuple[str, str]]:
    """Parse a PNG text-chunk payload into (key, value) pairs.

    Handles tEXt (latin-1), zTXt (zlib-compressed text), and iTXt
    (UTF-8, optionally compressed). Malformed or undecodable chunks
    yield whatever pairs are recoverable. Over-budget compressed text
    raises ``PngTextBudgetExceeded`` so inspect/clean can refuse the
    chunk without allocating it.
    """
    entries: list[tuple[str, str]] = []
    if ctype == b"tEXt":
        key, sep, text = payload.partition(b"\x00")
        if sep:
            entries.append(
                (
                    key.decode("latin-1", errors="replace"),
                    text.decode("latin-1", errors="replace"),
                )
            )
    elif ctype == b"zTXt":
        key, sep, rest = payload.partition(b"\x00")
        if not sep or len(rest) < 2:
            return entries
        try:
            text = _zlib_decompress_bounded(rest[1:])
        except zlib.error:
            return entries
        entries.append(
            (
                key.decode("latin-1", errors="replace"),
                text.decode("latin-1", errors="replace"),
            )
        )
    elif ctype == b"iTXt":
        key, sep, rest = payload.partition(b"\x00")
        if not sep or len(rest) < 4:
            return entries
        comp_flag = rest[0]
        rest = rest[2:]  # skip compression flag + method
        _lang, sep2, rest = rest.partition(b"\x00")
        if not sep2:
            return entries
        _tkey, sep3, text = rest.partition(b"\x00")
        if not sep3:
            return entries
        if comp_flag == 1:
            try:
                text = _zlib_decompress_bounded(text)
            except zlib.error:
                return entries
        entries.append(
            (
                key.decode("latin-1", errors="replace"),
                text.decode("utf-8", errors="replace"),
            )
        )
    return entries


def _generator_product_hits(entries: list[tuple[str, str]]) -> list[str]:
    """Product-name hits scoped to generator-bearing text-chunk keys.

    Returns labels like "Software=ChatGPT" (one per matching product).
    Matching is a case-insensitive substring check on the value, mirroring
    _contains_any, but only for _GENERATOR_TEXT_KEYS values.
    """
    hits: list[str] = []
    for key, value in entries:
        if key.strip().lower() not in _GENERATOR_TEXT_KEYS:
            continue
        low = value.lower()
        for product in AI_GENERATOR_PRODUCTS:
            label = product.decode("ascii", errors="replace")
            if label.lower() in low:
                hits.append(f"{key.strip()}={label}")
    return hits
