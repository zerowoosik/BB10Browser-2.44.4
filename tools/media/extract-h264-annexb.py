#!/usr/bin/env python3
"""Extract an AVC track from a non-fragmented MP4 as Annex-B H.264.

This intentionally implements only the small ISO BMFF surface required by the
deterministic E22 fixtures.  It rejects fragmented files and malformed sample
tables instead of guessing, so generated decoder evidence remains reproducible.
"""

from __future__ import annotations

import argparse
import struct
from dataclasses import dataclass
from pathlib import Path
from typing import Iterator


class MP4Error(RuntimeError):
    pass


@dataclass(frozen=True)
class Box:
    kind: bytes
    start: int
    payload: int
    end: int


def boxes(data: bytes, start: int, end: int) -> Iterator[Box]:
    offset = start
    while offset + 8 <= end:
        size, kind = struct.unpack_from(">I4s", data, offset)
        header = 8
        if size == 1:
            if offset + 16 > end:
                raise MP4Error("truncated extended-size box")
            size = struct.unpack_from(">Q", data, offset + 8)[0]
            header = 16
        elif size == 0:
            size = end - offset
        if size < header or offset + size > end:
            raise MP4Error(f"invalid {kind!r} box size at {offset}")
        yield Box(kind, offset, offset + header, offset + size)
        offset += size
    if offset != end:
        raise MP4Error(f"trailing bytes in box range {start}:{end}")


def child(data: bytes, parent: Box, kind: bytes) -> Box:
    matches = [candidate for candidate in boxes(data, parent.payload, parent.end)
               if candidate.kind == kind]
    if len(matches) != 1:
        raise MP4Error(
            f"expected one {kind!r} in {parent.kind!r}, found {len(matches)}")
    return matches[0]


def full_box_entries(data: bytes, box: Box, row_words: int) -> list[tuple[int, ...]]:
    if box.payload + 8 > box.end:
        raise MP4Error(f"truncated {box.kind!r} full box")
    count = struct.unpack_from(">I", data, box.payload + 4)[0]
    row_size = row_words * 4
    begin = box.payload + 8
    if begin + count * row_size != box.end:
        raise MP4Error(f"unexpected {box.kind!r} table size")
    return [struct.unpack_from(">" + "I" * row_words, data,
                               begin + index * row_size)
            for index in range(count)]


def find_avc_track(data: bytes) -> tuple[Box, Box]:
    top = list(boxes(data, 0, len(data)))
    if any(candidate.kind == b"moof" for candidate in top):
        raise MP4Error("fragmented MP4 is outside this fixture extractor")
    moov_matches = [candidate for candidate in top if candidate.kind == b"moov"]
    if len(moov_matches) != 1:
        raise MP4Error("expected exactly one moov box")
    for trak in boxes(data, moov_matches[0].payload, moov_matches[0].end):
        if trak.kind != b"trak":
            continue
        mdia = child(data, trak, b"mdia")
        hdlr = child(data, mdia, b"hdlr")
        if hdlr.payload + 12 > hdlr.end or data[hdlr.payload + 8:hdlr.payload + 12] != b"vide":
            continue
        stbl = child(data, child(data, mdia, b"minf"), b"stbl")
        stsd = child(data, stbl, b"stsd")
        if stsd.payload + 8 > stsd.end:
            raise MP4Error("truncated stsd")
        count = struct.unpack_from(">I", data, stsd.payload + 4)[0]
        entries = list(boxes(data, stsd.payload + 8, stsd.end))
        if count != len(entries) or len(entries) != 1 or entries[0].kind not in (b"avc1", b"avc3"):
            raise MP4Error("fixture video track is not a single AVC sample entry")
        return stbl, entries[0]
    raise MP4Error("no AVC video track found")


def avcc_parameters(data: bytes, sample_entry: Box) -> tuple[int, list[bytes]]:
    visual_sample_entry_bytes = 78
    children_start = sample_entry.payload + visual_sample_entry_bytes
    if children_start > sample_entry.end:
        raise MP4Error("truncated AVC visual sample entry")
    avcc_matches = [candidate for candidate in boxes(data, children_start,
                                                     sample_entry.end)
                    if candidate.kind == b"avcC"]
    if len(avcc_matches) != 1:
        raise MP4Error("expected one avcC box")
    payload = memoryview(data)[avcc_matches[0].payload:avcc_matches[0].end]
    if len(payload) < 7 or payload[0] != 1:
        raise MP4Error("unsupported avcC record")
    length_size = (payload[4] & 3) + 1
    offset = 6
    parameter_sets: list[bytes] = []
    sps_count = payload[5] & 31
    for count in (sps_count, None):
        if count is None:
            if offset >= len(payload):
                raise MP4Error("truncated avcC PPS count")
            count = payload[offset]
            offset += 1
        for _ in range(count):
            if offset + 2 > len(payload):
                raise MP4Error("truncated avcC parameter-set length")
            size = struct.unpack_from(">H", payload, offset)[0]
            offset += 2
            if not size or offset + size > len(payload):
                raise MP4Error("invalid avcC parameter set")
            parameter_sets.append(bytes(payload[offset:offset + size]))
            offset += size
    return length_size, parameter_sets


def sample_sizes(data: bytes, stbl: Box) -> list[int]:
    stsz = child(data, stbl, b"stsz")
    if stsz.payload + 12 > stsz.end:
        raise MP4Error("truncated stsz")
    common_size, count = struct.unpack_from(">II", data, stsz.payload + 4)
    if common_size:
        if stsz.payload + 12 != stsz.end:
            raise MP4Error("unexpected constant-size stsz payload")
        return [common_size] * count
    begin = stsz.payload + 12
    if begin + count * 4 != stsz.end:
        raise MP4Error("unexpected variable-size stsz payload")
    return list(struct.unpack_from(">" + "I" * count, data, begin))


def chunk_offsets(data: bytes, stbl: Box) -> list[int]:
    candidates = [candidate for candidate in boxes(data, stbl.payload, stbl.end)
                  if candidate.kind in (b"stco", b"co64")]
    if len(candidates) != 1:
        raise MP4Error("expected one chunk-offset table")
    table = candidates[0]
    if table.payload + 8 > table.end:
        raise MP4Error("truncated chunk-offset table")
    count = struct.unpack_from(">I", data, table.payload + 4)[0]
    word_size = 4 if table.kind == b"stco" else 8
    begin = table.payload + 8
    if begin + count * word_size != table.end:
        raise MP4Error("unexpected chunk-offset table size")
    code = ">" + ("I" if word_size == 4 else "Q") * count
    return list(struct.unpack_from(code, data, begin))


def ordered_samples(data: bytes, stbl: Box) -> list[bytes]:
    sizes = sample_sizes(data, stbl)
    offsets = chunk_offsets(data, stbl)
    stsc = full_box_entries(data, child(data, stbl, b"stsc"), 3)
    if not stsc or stsc[0][0] != 1:
        raise MP4Error("invalid first stsc entry")
    samples: list[bytes] = []
    sample_index = 0
    stsc_index = 0
    for chunk_number, offset in enumerate(offsets, start=1):
        while (stsc_index + 1 < len(stsc) and
               chunk_number >= stsc[stsc_index + 1][0]):
            stsc_index += 1
        samples_per_chunk = stsc[stsc_index][1]
        for _ in range(samples_per_chunk):
            if sample_index >= len(sizes):
                raise MP4Error("stsc describes more samples than stsz")
            size = sizes[sample_index]
            if not size or offset + size > len(data):
                raise MP4Error("sample points outside the MP4")
            samples.append(data[offset:offset + size])
            offset += size
            sample_index += 1
    if sample_index != len(sizes):
        raise MP4Error("stsc describes fewer samples than stsz")
    return samples


def to_annex_b(sample: bytes, length_size: int) -> bytes:
    output = bytearray()
    offset = 0
    while offset < len(sample):
        if offset + length_size > len(sample):
            raise MP4Error("truncated AVC NAL length")
        size = int.from_bytes(sample[offset:offset + length_size], "big")
        offset += length_size
        if not size or offset + size > len(sample):
            raise MP4Error("invalid AVC NAL size")
        output += b"\x00\x00\x00\x01"
        output += sample[offset:offset + size]
        offset += size
    return bytes(output)


def extract(source: Path, destination: Path) -> tuple[int, int]:
    data = source.read_bytes()
    stbl, sample_entry = find_avc_track(data)
    length_size, parameter_sets = avcc_parameters(data, sample_entry)
    samples = ordered_samples(data, stbl)
    with destination.open("wb") as output:
        for parameter_set in parameter_sets:
            output.write(b"\x00\x00\x00\x01")
            output.write(parameter_set)
        for sample in samples:
            output.write(to_annex_b(sample, length_size))
    return len(samples), destination.stat().st_size


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    arguments = parser.parse_args()
    samples, output_bytes = extract(arguments.source, arguments.destination)
    print(f"H264_ANNEXB_EXTRACT_OK samples={samples} bytes={output_bytes} "
          f"output={arguments.destination}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
