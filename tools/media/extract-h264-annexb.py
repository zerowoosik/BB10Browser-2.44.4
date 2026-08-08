#!/usr/bin/env python3
"""Extract an AVC track from a non-fragmented MP4 as Annex-B or MPEG-TS.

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


def mpeg_crc32(payload: bytes) -> int:
    value = 0xFFFFFFFF
    for byte in payload:
        value ^= byte << 24
        for _ in range(8):
            value = ((value << 1) ^ 0x04C11DB7) & 0xFFFFFFFF \
                if value & 0x80000000 else (value << 1) & 0xFFFFFFFF
    return value


def psi_packet(pid: int, section: bytes, continuity: int) -> bytes:
    payload = b"\x00" + section
    if len(payload) > 184:
        raise MP4Error("PSI section does not fit one TS packet")
    header = bytes((0x47, 0x40 | ((pid >> 8) & 31), pid & 255,
                    0x10 | (continuity & 15)))
    return header + payload + b"\xFF" * (184 - len(payload))


def pat_packet(continuity: int) -> bytes:
    body = bytes((
        0x00, 0xB0, 0x0D,
        0x00, 0x01, 0xC1, 0x00, 0x00,
        0x00, 0x01, 0xF0, 0x00,
    ))
    section = body + struct.pack(">I", mpeg_crc32(body))
    return psi_packet(0x0000, section, continuity)


def pmt_packet(continuity: int) -> bytes:
    body = bytes((
        0x02, 0xB0, 0x12,
        0x00, 0x01, 0xC1, 0x00, 0x00,
        0xE1, 0x00,
        0xF0, 0x00,
        0x1B, 0xE1, 0x00, 0xF0, 0x00,
    ))
    section = body + struct.pack(">I", mpeg_crc32(body))
    return psi_packet(0x1000, section, continuity)


def encoded_pts(value: int) -> bytes:
    value &= (1 << 33) - 1
    return bytes((
        0x20 | (((value >> 30) & 7) << 1) | 1,
        (value >> 22) & 255,
        (((value >> 15) & 127) << 1) | 1,
        (value >> 7) & 255,
        ((value & 127) << 1) | 1,
    ))


def encoded_pcr(value: int) -> bytes:
    base = value & ((1 << 33) - 1)
    packed = (base << 15) | (0x3F << 9)
    return packed.to_bytes(6, "big")


def pes_packets(payload: bytes, pts: int, continuity: int) -> tuple[list[bytes], int]:
    pes = (b"\x00\x00\x01\xE0\x00\x00\x80\x80\x05" +
           encoded_pts(pts) + payload)
    packets: list[bytes] = []
    offset = 0
    first = True
    while offset < len(pes):
        remaining = len(pes) - offset
        minimum_adaptation = 7 if first else 0
        maximum_payload = 183 - minimum_adaptation
        take = min(remaining, maximum_payload if first else 184)
        needs_adaptation = first or take < 184
        control = 0x30 if needs_adaptation else 0x10
        header = bytes((
            0x47,
            (0x40 if first else 0x00) | 0x01,
            0x00,
            control | (continuity & 15),
        ))
        continuity = (continuity + 1) & 15
        packet = bytearray(header)
        if needs_adaptation:
            adaptation_length = 183 - take
            if adaptation_length < minimum_adaptation:
                raise MP4Error("invalid TS adaptation length")
            packet.append(adaptation_length)
            if adaptation_length:
                packet.append(0x10 if first else 0x00)
                used = 1
                if first:
                    packet.extend(encoded_pcr(pts))
                    used += 6
                packet.extend(b"\xFF" * (adaptation_length - used))
        packet.extend(pes[offset:offset + take])
        if len(packet) != 188:
            raise MP4Error(f"internal TS packet size error: {len(packet)}")
        packets.append(bytes(packet))
        offset += take
        first = False
    return packets, continuity


def sample_nal_types(sample: bytes, length_size: int) -> set[int]:
    kinds: set[int] = set()
    offset = 0
    while offset < len(sample):
        if offset + length_size > len(sample):
            raise MP4Error("truncated AVC sample while classifying NAL units")
        size = int.from_bytes(sample[offset:offset + length_size], "big")
        offset += length_size
        if not size or offset + size > len(sample):
            raise MP4Error("invalid AVC sample while classifying NAL units")
        kinds.add(sample[offset] & 31)
        offset += size
    return kinds


def write_mpeg_ts(destination: Path, parameter_sets: list[bytes],
                  samples: list[bytes], length_size: int,
                  frame_rate: int) -> None:
    if frame_rate <= 0 or 90000 % frame_rate:
        raise MP4Error("fixture frame rate must divide the 90 kHz TS clock")
    pat_continuity = 0
    pmt_continuity = 0
    video_continuity = 0
    clock_step = 90000 // frame_rate
    parameter_payload = b"".join(
        b"\x00\x00\x00\x01" + value for value in parameter_sets)
    access_unit_delimiter = b"\x00\x00\x00\x01\x09\xF0"
    with destination.open("wb") as output:
        for index, sample in enumerate(samples):
            if index % frame_rate == 0:
                output.write(pat_packet(pat_continuity))
                output.write(pmt_packet(pmt_continuity))
                pat_continuity = (pat_continuity + 1) & 15
                pmt_continuity = (pmt_continuity + 1) & 15
            kinds = sample_nal_types(sample, length_size)
            access_unit = access_unit_delimiter
            if index == 0 or 5 in kinds:
                access_unit += parameter_payload
            access_unit += to_annex_b(sample, length_size)
            packets, video_continuity = pes_packets(
                access_unit, index * clock_step, video_continuity)
            for packet in packets:
                output.write(packet)


def extract(source: Path, destination: Path, output_format: str,
            frame_rate: int) -> tuple[int, int]:
    data = source.read_bytes()
    stbl, sample_entry = find_avc_track(data)
    length_size, parameter_sets = avcc_parameters(data, sample_entry)
    samples = ordered_samples(data, stbl)
    if output_format == "mpegts":
        write_mpeg_ts(destination, parameter_sets, samples, length_size,
                      frame_rate)
    else:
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
    parser.add_argument("--format", choices=("annexb", "mpegts"),
                        default="annexb")
    parser.add_argument("--frame-rate", type=int, default=60)
    arguments = parser.parse_args()
    samples, output_bytes = extract(arguments.source, arguments.destination,
                                    arguments.format, arguments.frame_rate)
    print(f"H264_FIXTURE_EXTRACT_OK format={arguments.format} "
          f"samples={samples} bytes={output_bytes} output={arguments.destination}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
