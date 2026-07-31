#!/usr/bin/env python3
"""Analyze BB10Browser44 RAM-only interaction latency records.

The app and WPE compositor append one-line records to the same file in
``/dev/shmem`` when ``interaction-metrics=on``.  This tool joins those records
by interaction sequence and reports latency/stall distributions separately for
each input log (run) and for the phase in which input began (loading/loaded).
``--kind trackpad`` isolates Q20 optical-trackpad groups from touch input.

Only numeric timing/state fields are consumed.  The metric format deliberately
contains no URL, DOM, key, or pointer-coordinate data, and this analyzer makes
no assumptions about any of them.

Typical use::

    python3 tools/device/analyze-interaction-metrics.py \
        baseline=/path/to/baseline.log candidate=/path/to/candidate.log

Each argument is either ``PATH`` or ``LABEL=PATH``.  A present is expected only
after APP_DISPATCH: a touch/tap which never scrolls is not counted as a missing
present.  Structural validation failures (duplicates, missing required fields,
or impossible/non-monotonic timestamps) make the command exit with status 2.
Incomplete gestures and missing compositor presents are measurements and are
reported without making the parser fail.
"""

import argparse
import io
import math
import os
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path
from typing import Dict, Iterable, List, Mapping, Optional, Sequence, TextIO, Tuple


RECORD_NAMES = (
    "APP_INPUT",
    "APP_DISPATCH",
    "APP_SUMMARY",
    "WPE_PRESENT_PROXY",
)
RECORD_RE = re.compile(r"\b(" + "|".join(RECORD_NAMES) + r")\b")
FIELD_RE = re.compile(r"([A-Za-z_][A-Za-z0-9_]*)=([^\s]+)")
INTEGER_RE = re.compile(r"^-?\d+$")

REQUIRED_FIELDS = {
    "APP_INPUT": ("seq", "kind", "input_ms", "loading"),
    "APP_DISPATCH": (
        "seq",
        "kind",
        "dispatch_ms",
        "input_to_dispatch_ms",
        "loading",
        "present_expected",
    ),
    "APP_SUMMARY": (
        "seq",
        "kind",
        "input_ms",
        "move_ms",
        "axis_ms",
        "dispatch_ms",
        "dispatch_return_ms",
        "end_ms",
        "input_to_move_ms",
        "input_to_axis_ms",
        "input_to_dispatch_ms",
        "input_to_dispatch_return_ms",
        "max_loop_gap_ms",
        "max_glib_ms",
        "max_glib_events",
        "max_loop_work_ms",
        "gap33",
        "gap50",
        "gap100",
        "loading",
        "present_expected",
        "reason",
    ),
    "WPE_PRESENT_PROXY": (
        "seq",
        "kind",
        "input_ms",
        "move_ms",
        "dispatch_ms",
        "scroll_ms",
        "frame_begin_ms",
        "apply_done_ms",
        "paint_done_ms",
        "swap_done_ms",
        "did_ms",
        "input_to_swap_ms",
        "dispatch_to_swap_ms",
    ),
}


@dataclass
class Record:
    name: str
    fields: Dict[str, object]
    line: int

    def integer(self, key: str) -> Optional[int]:
        value = self.fields.get(key)
        return value if isinstance(value, int) else None


@dataclass
class Interaction:
    sequence: int
    records: Dict[str, Record] = field(default_factory=dict)

    def record(self, name: str) -> Optional[Record]:
        return self.records.get(name)

    def value(self, name: str, key: str) -> Optional[int]:
        record = self.record(name)
        return record.integer(key) if record else None

    def first_value(self, candidates: Sequence[Tuple[str, str]]) -> Optional[int]:
        for record_name, key in candidates:
            value = self.value(record_name, key)
            if value is not None:
                return value
        return None

    @property
    def input_ms(self) -> Optional[int]:
        return self.first_value((
            ("APP_INPUT", "input_ms"),
            ("APP_SUMMARY", "input_ms"),
            ("WPE_PRESENT_PROXY", "input_ms"),
        ))

    @property
    def dispatch_ms(self) -> Optional[int]:
        return self.first_value((
            ("APP_DISPATCH", "dispatch_ms"),
            ("APP_SUMMARY", "dispatch_ms"),
            ("WPE_PRESENT_PROXY", "dispatch_ms"),
        ))

    @property
    def phase(self) -> str:
        # Phase means the state when the gesture began.  A load may legitimately
        # finish before APP_SUMMARY, so later loading fields are not required to
        # match APP_INPUT.
        loading = self.value("APP_INPUT", "loading")
        if loading is None:
            loading = self.first_value((
                ("APP_DISPATCH", "loading"),
                ("APP_SUMMARY", "loading"),
            ))
        if loading == 1:
            return "loading"
        if loading == 0:
            return "loaded"
        return "unknown"

    @property
    def kind(self) -> Optional[int]:
        return self.first_value((
            ("APP_INPUT", "kind"),
            ("APP_DISPATCH", "kind"),
            ("APP_SUMMARY", "kind"),
            ("WPE_PRESENT_PROXY", "kind"),
        ))


@dataclass
class ParsedRun:
    label: str
    path: str
    interactions: Dict[int, Interaction]
    records_seen: int
    ignored_lines: int
    errors: List[str]
    warnings: List[str]


def _field_values(line: str) -> Tuple[Dict[str, object], List[str]]:
    fields: Dict[str, object] = {}
    duplicates: List[str] = []
    for key, raw_value in FIELD_RE.findall(line):
        if key in fields:
            duplicates.append(key)
        fields[key] = int(raw_value) if INTEGER_RE.match(raw_value) else raw_value
    return fields, duplicates


def parse_stream(stream: Iterable[str], label: str, path: str) -> ParsedRun:
    interactions: Dict[int, Interaction] = {}
    errors: List[str] = []
    warnings: List[str] = []
    ignored_lines = 0
    records_seen = 0
    primary_timestamps: Dict[str, List[Tuple[int, int]]] = {
        name: [] for name in RECORD_NAMES
    }
    primary_key = {
        "APP_INPUT": "input_ms",
        "APP_DISPATCH": "dispatch_ms",
        "APP_SUMMARY": "end_ms",
        "WPE_PRESENT_PROXY": "swap_done_ms",
    }
    input_sequences: List[Tuple[int, int]] = []

    for line_number, line in enumerate(stream, 1):
        match = RECORD_RE.search(line)
        if not match:
            ignored_lines += 1
            continue
        name = match.group(1)
        fields, duplicate_fields = _field_values(line[match.start():])
        records_seen += 1

        if duplicate_fields:
            errors.append(
                "line {} {} has duplicate field(s): {}".format(
                    line_number, name, ", ".join(sorted(set(duplicate_fields)))))

        missing = [key for key in REQUIRED_FIELDS[name] if key not in fields]
        non_integer = [
            key for key in REQUIRED_FIELDS[name]
            if key != "reason" and key in fields and not isinstance(fields[key], int)
        ]
        if missing:
            errors.append(
                "line {} {} missing field(s): {}".format(
                    line_number, name, ", ".join(missing)))
        if non_integer:
            errors.append(
                "line {} {} has non-integer field(s): {}".format(
                    line_number, name, ", ".join(non_integer)))

        sequence = fields.get("seq")
        if not isinstance(sequence, int):
            # The malformed record cannot be joined safely.
            continue
        if sequence <= 0:
            errors.append("line {} {} has non-positive seq={}".format(
                line_number, name, sequence))

        interaction = interactions.setdefault(sequence, Interaction(sequence))
        if name in interaction.records:
            errors.append(
                "line {} duplicate {} for seq={} (first at line {})".format(
                    line_number, name, sequence,
                    interaction.records[name].line))
        else:
            interaction.records[name] = Record(name, fields, line_number)

        timestamp = fields.get(primary_key[name])
        if isinstance(timestamp, int):
            primary_timestamps[name].append((line_number, timestamp))
        if name == "APP_INPUT":
            input_sequences.append((line_number, sequence))

    for name, points in primary_timestamps.items():
        for (previous_line, previous), (line_number, current) in zip(
                points, points[1:]):
            if current < previous:
                errors.append(
                    "{} timestamp is non-monotonic: line {}={} then line {}={}".format(
                        name, previous_line, previous, line_number, current))

    for (previous_line, previous), (line_number, current) in zip(
            input_sequences, input_sequences[1:]):
        if current <= previous:
            errors.append(
                "APP_INPUT seq is not strictly increasing: line {}={} then "
                "line {}={}; split process runs into separate files".format(
                    previous_line, previous, line_number, current))

    for sequence in sorted(interactions):
        _validate_interaction(interactions[sequence], errors, warnings)

    return ParsedRun(
        label=label,
        path=path,
        interactions=interactions,
        records_seen=records_seen,
        ignored_lines=ignored_lines,
        errors=errors,
        warnings=warnings,
    )


def _validate_equal_values(interaction: Interaction, key: str,
                           sources: Sequence[str], errors: List[str]) -> None:
    values: List[Tuple[str, int, int]] = []
    for source in sources:
        record = interaction.record(source)
        if not record:
            continue
        value = record.integer(key)
        if value is not None:
            values.append((source, record.line, value))
    if values and any(value != values[0][2] for _, _, value in values[1:]):
        rendered = ", ".join("{}@{}={}".format(*item) for item in values)
        errors.append("seq={} inconsistent {}: {}".format(
            interaction.sequence, key, rendered))


def _validate_delta(interaction: Interaction, record_name: str,
                    delta_key: str, end_key: str, start_key: str,
                    errors: List[str], allow_missing_event: bool = False) -> None:
    record = interaction.record(record_name)
    if not record:
        return
    delta = record.integer(delta_key)
    end = record.integer(end_key)
    start = record.integer(start_key)
    if delta is None or end is None or start is None:
        return
    expected = -1 if allow_missing_event and end <= 0 else end - start
    if delta != expected:
        errors.append(
            "seq={} {} {}={} but {}-{}={}".format(
                interaction.sequence, record_name, delta_key, delta,
                end_key, start_key, expected))


def _validate_chain(interaction: Interaction, record_name: str,
                    keys: Sequence[str], errors: List[str]) -> None:
    record = interaction.record(record_name)
    if not record:
        return
    points = [(key, record.integer(key)) for key in keys]
    points = [(key, value) for key, value in points if value is not None]
    for (left_key, left), (right_key, right) in zip(points, points[1:]):
        if right < left:
            errors.append(
                "seq={} {} non-monotonic: {}={} > {}={}".format(
                    interaction.sequence, record_name,
                    left_key, left, right_key, right))


def _validate_interaction(interaction: Interaction, errors: List[str],
                          warnings: List[str]) -> None:
    sequence = interaction.sequence
    _validate_equal_values(interaction, "kind", RECORD_NAMES, errors)
    _validate_equal_values(
        interaction, "input_ms",
        ("APP_INPUT", "APP_SUMMARY", "WPE_PRESENT_PROXY"), errors)
    _validate_equal_values(
        interaction, "dispatch_ms",
        ("APP_DISPATCH", "APP_SUMMARY", "WPE_PRESENT_PROXY"), errors)
    _validate_equal_values(
        interaction, "move_ms",
        ("APP_SUMMARY", "WPE_PRESENT_PROXY"), errors)
    _validate_equal_values(
        interaction, "present_expected",
        ("APP_DISPATCH", "APP_SUMMARY"), errors)

    summary = interaction.record("APP_SUMMARY")
    if summary:
        input_ms = summary.integer("input_ms")
        end_ms = summary.integer("end_ms")
        if input_ms is not None and end_ms is not None and end_ms < input_ms:
            errors.append("seq={} APP_SUMMARY end_ms precedes input_ms".format(
                sequence))
        for key in ("move_ms", "axis_ms", "dispatch_ms",
                    "dispatch_return_ms"):
            value = summary.integer(key)
            if (input_ms is not None and value is not None and value > 0
                    and value < input_ms):
                errors.append(
                    "seq={} APP_SUMMARY {} precedes input_ms".format(
                        sequence, key))
            if (end_ms is not None and value is not None and value > 0
                    and value > end_ms):
                errors.append(
                    "seq={} APP_SUMMARY {} follows end_ms".format(
                        sequence, key))

    _validate_delta(interaction, "APP_DISPATCH", "input_to_dispatch_ms",
                    "dispatch_ms", "input_ms", errors)
    # APP_DISPATCH does not carry input_ms; validate it against the joined
    # APP_INPUT value explicitly.
    dispatch = interaction.record("APP_DISPATCH")
    if dispatch and interaction.input_ms is not None:
        dispatch_ms = dispatch.integer("dispatch_ms")
        reported = dispatch.integer("input_to_dispatch_ms")
        if (dispatch_ms is not None and reported is not None
                and reported != dispatch_ms - interaction.input_ms):
            errors.append(
                "seq={} APP_DISPATCH input_to_dispatch_ms={} but joined "
                "dispatch_ms-input_ms={}".format(
                    sequence, reported, dispatch_ms - interaction.input_ms))

    _validate_delta(interaction, "APP_SUMMARY", "input_to_move_ms",
                    "move_ms", "input_ms", errors, allow_missing_event=True)
    _validate_delta(interaction, "APP_SUMMARY", "input_to_axis_ms",
                    "axis_ms", "input_ms", errors, allow_missing_event=True)
    _validate_delta(interaction, "APP_SUMMARY", "input_to_dispatch_ms",
                    "dispatch_ms", "input_ms", errors, allow_missing_event=True)
    _validate_delta(interaction, "APP_SUMMARY",
                    "input_to_dispatch_return_ms", "dispatch_return_ms",
                    "input_ms", errors, allow_missing_event=True)
    _validate_delta(interaction, "WPE_PRESENT_PROXY", "input_to_swap_ms",
                    "swap_done_ms", "input_ms", errors)
    _validate_delta(interaction, "WPE_PRESENT_PROXY", "dispatch_to_swap_ms",
                    "swap_done_ms", "dispatch_ms", errors)
    _validate_chain(
        interaction, "WPE_PRESENT_PROXY",
        ("input_ms", "move_ms", "dispatch_ms", "scroll_ms",
         "frame_begin_ms", "apply_done_ms", "paint_done_ms",
         "swap_done_ms", "did_ms"), errors)

    present = interaction.record("WPE_PRESENT_PROXY")
    if present and not interaction.record("APP_INPUT"):
        errors.append("seq={} WPE_PRESENT_PROXY has no APP_INPUT".format(sequence))
    if present and not dispatch:
        errors.append("seq={} WPE_PRESENT_PROXY has no APP_DISPATCH".format(
            sequence))
    if dispatch and not interaction.record("APP_INPUT"):
        errors.append("seq={} APP_DISPATCH has no APP_INPUT".format(sequence))
    if summary and not interaction.record("APP_INPUT"):
        errors.append("seq={} APP_SUMMARY has no APP_INPUT".format(sequence))

    for record_name in ("APP_INPUT", "APP_DISPATCH", "APP_SUMMARY"):
        record = interaction.record(record_name)
        if not record:
            continue
        loading = record.integer("loading")
        if loading not in (0, 1):
            errors.append("seq={} {} invalid loading={}".format(
                sequence, record_name, loading))
    for record_name in ("APP_DISPATCH", "APP_SUMMARY"):
        record = interaction.record(record_name)
        if not record:
            continue
        expected = record.integer("present_expected")
        if expected not in (0, 1):
            errors.append("seq={} {} invalid present_expected={}".format(
                sequence, record_name, expected))
    if present and dispatch and dispatch.integer("present_expected") == 0:
        errors.append("seq={} unexpected WPE_PRESENT_PROXY for non-scroll path".format(
            sequence))

    if summary:
        for key in ("max_loop_gap_ms", "max_glib_ms", "max_glib_events",
                    "max_loop_work_ms", "gap33", "gap50", "gap100"):
            value = summary.integer(key)
            if value is not None and value < 0:
                errors.append("seq={} APP_SUMMARY invalid {}={}".format(
                    sequence, key, value))

    if interaction.record("APP_INPUT") and not summary:
        warnings.append("seq={} has no APP_SUMMARY (interrupted/incomplete)".format(
            sequence))


def parse_file(label: str, path: str) -> ParsedRun:
    with open(path, "r", encoding="utf-8", errors="replace") as stream:
        return parse_stream(stream, label, path)


def _nearest_rank(values: Sequence[int], percentile: float) -> Optional[int]:
    if not values:
        return None
    ordered = sorted(values)
    rank = max(1, int(math.ceil(percentile * len(ordered))))
    return ordered[min(len(ordered) - 1, rank - 1)]


def _stats(values: Sequence[int]) -> str:
    if not values:
        return "n=0"
    return "n={} p50={} p95={} p99={} max={}".format(
        len(values),
        _nearest_rank(values, 0.50),
        _nearest_rank(values, 0.95),
        _nearest_rank(values, 0.99),
        max(values),
    )


def _latency(interaction: Interaction, event_key: str) -> Optional[int]:
    input_ms = interaction.input_ms
    if input_ms is None:
        return None
    event_ms = interaction.first_value((
        ("APP_SUMMARY", event_key),
        ("WPE_PRESENT_PROXY", event_key),
    ))
    if event_ms is None or event_ms <= 0:
        return None
    return event_ms - input_ms


def _group_metrics(interactions: Sequence[Interaction],
                   freeze_ms: int) -> Mapping[str, object]:
    dispatched = [item for item in interactions if item.dispatch_ms is not None
                  and item.dispatch_ms > 0]
    expected = [item for item in dispatched
                if item.value("APP_DISPATCH", "present_expected") == 1]
    presented = [item for item in expected
                 if item.record("WPE_PRESENT_PROXY")]
    missing_present = [item for item in expected
                       if not item.record("WPE_PRESENT_PROXY")]
    summaries = [item.record("APP_SUMMARY") for item in interactions]
    summaries = [record for record in summaries if record is not None]

    input_to_swap = [
        item.value("WPE_PRESENT_PROXY", "input_to_swap_ms")
        for item in presented
    ]
    input_to_swap = [value for value in input_to_swap if value is not None]
    dispatch_to_swap = [
        item.value("WPE_PRESENT_PROXY", "dispatch_to_swap_ms")
        for item in presented
    ]
    dispatch_to_swap = [value for value in dispatch_to_swap if value is not None]
    max_loop_gap = [record.integer("max_loop_gap_ms") for record in summaries]
    max_loop_gap = [value for value in max_loop_gap if value is not None]

    freeze_sequences = set()
    for item in presented:
        value = item.value("WPE_PRESENT_PROXY", "input_to_swap_ms")
        if value is not None and value >= freeze_ms:
            freeze_sequences.add(item.sequence)
    for item in interactions:
        value = item.value("APP_SUMMARY", "max_loop_gap_ms")
        if value is not None and value >= freeze_ms:
            freeze_sequences.add(item.sequence)

    return {
        "count": len(interactions),
        "dispatch_count": len(dispatched),
        "present_expected_count": len(expected),
        "present_count": len(presented),
        "missing_present": len(missing_present),
        "missing_present_sequences": [item.sequence for item in missing_present],
        "missing_summary": sum(
            1 for item in interactions if not item.record("APP_SUMMARY")),
        "no_dispatch": len(interactions) - len(dispatched),
        "phase_changes": sum(
            1 for item in interactions
            if item.value("APP_INPUT", "loading") is not None
            and item.value("APP_SUMMARY", "loading") is not None
            and item.value("APP_INPUT", "loading")
                != item.value("APP_SUMMARY", "loading")),
        "input_to_move": [
            value for value in (_latency(item, "move_ms") for item in interactions)
            if value is not None
        ],
        "input_to_axis": [
            value for value in (_latency(item, "axis_ms") for item in interactions)
            if value is not None
        ],
        "input_to_dispatch": [
            item.dispatch_ms - item.input_ms
            for item in dispatched
            if item.input_ms is not None and item.dispatch_ms is not None
        ],
        "input_to_dispatch_return": [
            value for value in (
                _latency(item, "dispatch_return_ms") for item in interactions)
            if value is not None
        ],
        "input_to_swap": input_to_swap,
        "dispatch_to_swap": dispatch_to_swap,
        "dispatch_to_scroll": [
            item.value("WPE_PRESENT_PROXY", "scroll_ms") -
            item.value("WPE_PRESENT_PROXY", "dispatch_ms")
            for item in presented
            if item.value("WPE_PRESENT_PROXY", "scroll_ms") is not None
            and item.value("WPE_PRESENT_PROXY", "dispatch_ms") is not None
        ],
        "scroll_to_frame": [
            item.value("WPE_PRESENT_PROXY", "frame_begin_ms") -
            item.value("WPE_PRESENT_PROXY", "scroll_ms")
            for item in presented
            if item.value("WPE_PRESENT_PROXY", "frame_begin_ms") is not None
            and item.value("WPE_PRESENT_PROXY", "scroll_ms") is not None
        ],
        "frame_to_apply": [
            item.value("WPE_PRESENT_PROXY", "apply_done_ms") -
            item.value("WPE_PRESENT_PROXY", "frame_begin_ms")
            for item in presented
            if item.value("WPE_PRESENT_PROXY", "apply_done_ms") is not None
            and item.value("WPE_PRESENT_PROXY", "frame_begin_ms") is not None
        ],
        "apply_to_paint": [
            item.value("WPE_PRESENT_PROXY", "paint_done_ms") -
            item.value("WPE_PRESENT_PROXY", "apply_done_ms")
            for item in presented
            if item.value("WPE_PRESENT_PROXY", "paint_done_ms") is not None
            and item.value("WPE_PRESENT_PROXY", "apply_done_ms") is not None
        ],
        "paint_to_swap": [
            item.value("WPE_PRESENT_PROXY", "swap_done_ms") -
            item.value("WPE_PRESENT_PROXY", "paint_done_ms")
            for item in presented
            if item.value("WPE_PRESENT_PROXY", "swap_done_ms") is not None
            and item.value("WPE_PRESENT_PROXY", "paint_done_ms") is not None
        ],
        "swap_to_did": [
            item.value("WPE_PRESENT_PROXY", "did_ms") -
            item.value("WPE_PRESENT_PROXY", "swap_done_ms")
            for item in presented
            if item.value("WPE_PRESENT_PROXY", "did_ms") is not None
            and item.value("WPE_PRESENT_PROXY", "swap_done_ms") is not None
        ],
        "max_loop_gap": max_loop_gap,
        "max_glib": [
            value for value in (record.integer("max_glib_ms")
                                for record in summaries)
            if value is not None
        ],
        "max_loop_work": [
            value for value in (record.integer("max_loop_work_ms")
                                for record in summaries)
            if value is not None
        ],
        "gap33": sum(record.integer("gap33") or 0 for record in summaries),
        "gap50": sum(record.integer("gap50") or 0 for record in summaries),
        "gap100": sum(record.integer("gap100") or 0 for record in summaries),
        "freeze_count": len(freeze_sequences),
        "freeze_sequences": sorted(freeze_sequences),
    }


def _print_group(phase: str, interactions: Sequence[Interaction],
                 freeze_ms: int) -> None:
    metrics = _group_metrics(interactions, freeze_ms)
    print("  phase={} interactions={} dispatched={} present_expected={} presented={} "
          "missing_present={} no_dispatch={} missing_summary={} "
          "phase_changes={}".format(
              phase,
              metrics["count"],
              metrics["dispatch_count"],
              metrics["present_expected_count"],
              metrics["present_count"],
              metrics["missing_present"],
              metrics["no_dispatch"],
              metrics["missing_summary"],
              metrics["phase_changes"],
          ))
    print("    latency_ms input->move     [{}]".format(
        _stats(metrics["input_to_move"])))
    print("    latency_ms input->axis     [{}]".format(
        _stats(metrics["input_to_axis"])))
    print("    latency_ms input->dispatch [{}]".format(
        _stats(metrics["input_to_dispatch"])))
    print("    latency_ms input->dispatch-return [{}]".format(
        _stats(metrics["input_to_dispatch_return"])))
    print("    latency_ms input->swap     [{}]".format(
        _stats(metrics["input_to_swap"])))
    print("    latency_ms dispatch->swap  [{}]".format(
        _stats(metrics["dispatch_to_swap"])))
    print("    stage_ms   dispatch->scroll [{}]".format(
        _stats(metrics["dispatch_to_scroll"])))
    print("    stage_ms   scroll->frame    [{}]".format(
        _stats(metrics["scroll_to_frame"])))
    print("    stage_ms   frame->apply     [{}]".format(
        _stats(metrics["frame_to_apply"])))
    print("    stage_ms   apply->paint     [{}]".format(
        _stats(metrics["apply_to_paint"])))
    print("    stage_ms   paint->swap      [{}]".format(
        _stats(metrics["paint_to_swap"])))
    print("    stage_ms   swap->did        [{}]".format(
        _stats(metrics["swap_to_did"])))
    print("    stall_ms   max-loop-gap    [{}]".format(
        _stats(metrics["max_loop_gap"])))
    print("    stall_ms   max-glib        [{}]".format(
        _stats(metrics["max_glib"])))
    print("    stall_ms   max-loop-work   [{}]".format(
        _stats(metrics["max_loop_work"])))
    print("    gap_counts >33={} >50={} >100={} "
          "freeze_candidates(>={})={}".format(
              metrics["gap33"], metrics["gap50"], metrics["gap100"],
              freeze_ms, metrics["freeze_count"]))
    if metrics["missing_present_sequences"]:
        print("    missing_present_seq={}".format(
            ",".join(str(value)
                     for value in metrics["missing_present_sequences"])))
    if metrics["freeze_sequences"]:
        print("    freeze_candidate_seq={}".format(
            ",".join(str(value) for value in metrics["freeze_sequences"])))


def print_run(run: ParsedRun, freeze_ms: int,
              selected_kind: Optional[int], kind_label: str) -> None:
    interactions = [
        item for item in run.interactions.values()
        if selected_kind is None or item.kind == selected_kind
    ]
    print("== run={} path={} records={} interactions={} kind={} "
          "ignored_lines={} ==".format(
              run.label, run.path, run.records_seen, len(interactions),
              kind_label, run.ignored_lines))
    if run.errors:
        print("  validation=FAILED errors={}".format(len(run.errors)))
        for error in run.errors:
            print("    ERROR: {}".format(error))
    else:
        print("  validation=OK")
    for warning in run.warnings:
        print("    WARNING: {}".format(warning))

    phase_order = ("loading", "loaded", "unknown")
    groups = {
        phase: [item for item in interactions if item.phase == phase]
        for phase in phase_order
    }
    nonempty_phases = [phase for phase in phase_order if groups[phase]]
    if len(nonempty_phases) > 1:
        _print_group("all", interactions, freeze_ms)
    for phase in nonempty_phases:
        _print_group(phase, groups[phase], freeze_ms)


def _split_input(specification: str, used_labels: Dict[str, int]) -> Tuple[str, str]:
    if "=" in specification:
        label, path = specification.split("=", 1)
        if not label or not path:
            raise ValueError("invalid LABEL=PATH input: {}".format(specification))
    else:
        path = specification
        label = Path(path).stem or "run"
    count = used_labels.get(label, 0) + 1
    used_labels[label] = count
    if count > 1:
        label = "{}-{}".format(label, count)
    return label, path


def _self_test() -> None:
    valid = """\
APP_INPUT seq=1 kind=1 input_ms=1000 loading=1
APP_DISPATCH seq=1 kind=1 dispatch_ms=1010 input_to_dispatch_ms=10 loading=1 present_expected=1
WPE_PRESENT_PROXY seq=1 kind=1 input_ms=1000 move_ms=1004 dispatch_ms=1010 scroll_ms=1011 frame_begin_ms=1012 apply_done_ms=1014 paint_done_ms=1018 swap_done_ms=1020 did_ms=1021 input_to_swap_ms=20 dispatch_to_swap_ms=10
APP_SUMMARY seq=1 kind=1 input_ms=1000 move_ms=1004 axis_ms=1006 dispatch_ms=1010 dispatch_return_ms=1011 end_ms=1100 input_to_move_ms=4 input_to_axis_ms=6 input_to_dispatch_ms=10 input_to_dispatch_return_ms=11 max_loop_gap_ms=40 max_glib_ms=2 max_glib_events=3 max_loop_work_ms=5 gap33=1 gap50=0 gap100=0 loading=0 present_expected=1 reason=settled
APP_INPUT seq=2 kind=2 input_ms=2000 loading=0
APP_DISPATCH seq=2 kind=2 dispatch_ms=2003 input_to_dispatch_ms=3 loading=0 present_expected=1
APP_SUMMARY seq=2 kind=2 input_ms=2000 move_ms=2001 axis_ms=-1 dispatch_ms=2003 dispatch_return_ms=2004 end_ms=2100 input_to_move_ms=1 input_to_axis_ms=-1 input_to_dispatch_ms=3 input_to_dispatch_return_ms=4 max_loop_gap_ms=120 max_glib_ms=1 max_glib_events=1 max_loop_work_ms=3 gap33=2 gap50=1 gap100=1 loading=0 present_expected=1 reason=settled
"""
    run = parse_stream(io.StringIO(valid), "self-test", "<memory>")
    assert not run.errors, run.errors
    assert len(run.interactions) == 2
    assert run.interactions[1].kind == 1
    assert run.interactions[2].kind == 2
    loading = _group_metrics([run.interactions[1]], 100)
    loaded = _group_metrics([run.interactions[2]], 100)
    assert loading["input_to_swap"] == [20]
    assert loading["phase_changes"] == 1
    assert loaded["missing_present"] == 1
    assert loaded["freeze_count"] == 1

    invalid = """\
APP_INPUT seq=1 kind=1 input_ms=200 loading=0
APP_INPUT seq=1 kind=1 input_ms=100 loading=0
"""
    broken = parse_stream(io.StringIO(invalid), "broken", "<memory>")
    assert any("duplicate APP_INPUT" in error for error in broken.errors)
    assert any("non-monotonic" in error for error in broken.errors)
    assert any("not strictly increasing" in error for error in broken.errors)

    duplicate_field = parse_stream(io.StringIO(
        "APP_INPUT seq=1 seq=2 kind=1 input_ms=1 loading=0\n"),
        "duplicate-field", "<memory>")
    assert any("duplicate field" in error for error in duplicate_field.errors)

    orphan = parse_stream(io.StringIO(
        "WPE_PRESENT_PROXY seq=3 kind=1 input_ms=1 move_ms=2 "
        "dispatch_ms=3 scroll_ms=4 frame_begin_ms=5 apply_done_ms=6 "
        "paint_done_ms=7 swap_done_ms=8 did_ms=9 input_to_swap_ms=7 "
        "dispatch_to_swap_ms=5\n"), "orphan", "<memory>")
    assert any("no APP_INPUT" in error for error in orphan.errors)
    assert any("no APP_DISPATCH" in error for error in orphan.errors)

    horizontal = parse_stream(io.StringIO("""\
APP_INPUT seq=4 kind=1 input_ms=3000 loading=0
APP_DISPATCH seq=4 kind=1 dispatch_ms=3004 input_to_dispatch_ms=4 loading=0 present_expected=0
APP_SUMMARY seq=4 kind=1 input_ms=3000 move_ms=3001 axis_ms=3002 dispatch_ms=3004 dispatch_return_ms=3005 end_ms=3050 input_to_move_ms=1 input_to_axis_ms=2 input_to_dispatch_ms=4 input_to_dispatch_return_ms=5 max_loop_gap_ms=10 max_glib_ms=1 max_glib_events=1 max_loop_work_ms=2 gap33=0 gap50=0 gap100=0 loading=0 present_expected=0 reason=settled
"""), "horizontal", "<memory>")
    assert not horizontal.errors, horizontal.errors
    assert _group_metrics([horizontal.interactions[4]], 100)["missing_present"] == 0
    print("self-test: ok")


def main(argv: Optional[Sequence[str]] = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "logs", nargs="*", metavar="[LABEL=]PATH",
        help="RAM interaction log; each file is treated as one process run")
    parser.add_argument(
        "--freeze-ms", type=int, default=100,
        help="input-to-swap or max-loop-gap freeze-candidate threshold "
             "(default: 100)")
    parser.add_argument(
        "--kind", choices=("all", "touch", "trackpad"), default="all",
        help="input kind to report (default: all)")
    parser.add_argument(
        "--self-test", action="store_true",
        help="run the embedded parser/statistics smoke test")
    args = parser.parse_args(argv)

    if args.self_test:
        _self_test()
        return 0
    if not args.logs:
        parser.error("at least one [LABEL=]PATH is required")
    if args.freeze_ms <= 0:
        parser.error("--freeze-ms must be positive")

    runs: List[ParsedRun] = []
    used_labels: Dict[str, int] = {}
    for specification in args.logs:
        try:
            label, path = _split_input(specification, used_labels)
            runs.append(parse_file(label, path))
        except (OSError, ValueError) as error:
            print("{}: {}".format(specification, error), file=sys.stderr)
            return 2

    if not any(run.records_seen for run in runs):
        print("no interaction metric records found", file=sys.stderr)
        return 2
    kind_values = {"all": None, "touch": 1, "trackpad": 2}
    for index, run in enumerate(runs):
        if index:
            print()
        print_run(run, args.freeze_ms, kind_values[args.kind], args.kind)
    return 2 if any(run.errors for run in runs) else 0


if __name__ == "__main__":
    sys.exit(main())
