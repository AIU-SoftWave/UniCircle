#!/usr/bin/env python3
"""Redaction audit for CSE363 Milestone C submission material.

Scans `docs/07-verification/evidence/**` and `docs/**/*.md` for values that
must never be published: AWS account IDs, non-RFC1918 IPv4 addresses,
S3 presigned-URL query strings, real S3 bucket hostnames, private key
headers and non-placeholder `password=` values.

Every hit is reported as `file:line`, with the value masked. Nothing is
modified. Exit code is 1 when at least one hit needs human review, else 0.

Stdlib only. Usage:
    python3 redaction_audit.py [--root REPO_ROOT] [--out OUTPUT_FILE]
"""

from __future__ import annotations

import argparse
import re
import sys
from collections import Counter
from datetime import datetime, timezone
from pathlib import Path

# (file, line, category, masked value, verdict)
Finding = tuple[str, int, str, str, str]

# --------------------------------------------------------------------------
# Patterns
# --------------------------------------------------------------------------

ACCOUNT_ID_RE = re.compile(r"(?<![0-9a-fA-F-])\d{12}(?![0-9a-fA-F-])")
IPV4_RE = re.compile(r"(?<![\d.])(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})(?![\d.])")
X_AMZ_RE = re.compile(r"(?i)(X-Amz-(?:Signature|Credential))=([^&\s\"'`]*)")
# Every label is dot-separated and `.` is not in the label class, so the
# engine cannot split the same text in more than one way (linear matching).
S3_DOMAIN_RE = re.compile(r"(?i)([a-z0-9_*<>${}-]+(?:\.[a-z0-9_*<>${}-]+)*)\.amazonaws\.com")
S3_PATH_RE = re.compile(
    r"(?i)(?<![a-z0-9.-])s3(?:[.-][a-z0-9]+)*\.amazonaws\.com/([a-z0-9._<>${}*-]+)"
)
PRIVATE_KEY_RE = re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY-----")
PASSWORD_RE = re.compile(r"(?i)(password)\s*=\s*([\"']?)([^\s\"'`]*)")

BINARY_EXTENSIONS = {
    ".png", ".jpg", ".jpeg", ".gif", ".webp", ".ico", ".pdf", ".zip",
    ".gz", ".tgz", ".tar", ".bz2", ".xz", ".woff", ".woff2", ".ttf",
    ".otf", ".mp4", ".webm", ".sqlite", ".db",
}
GENERIC_BUCKET_NAMES = {"bucket", "my-bucket", "example-bucket", "your-bucket"}


def is_placeholder_token(value: str) -> bool:
    """True when a value is an explicit placeholder, not a real secret."""
    v = value.strip().strip("\"'")
    if not v:
        return True
    if any(ch in v for ch in "<>*${}"):
        return True
    upper = v.upper()
    if "REDACT" in upper or "CHANGE_ME" in upper or "CHANGEME" in upper:
        return True
    return "EXAMPLE" in upper or upper in {"NONE", "NULL", "TODO", "TBD"}


def is_generic_bucket(name: str) -> bool:
    return name.lower() in GENERIC_BUCKET_NAMES or is_placeholder_token(name)


def classify_ipv4(octets: list[int], line: str, end: int) -> str | None:
    """Return a finding label, or None when the address is allowed/ignored."""
    a, b, c, _d = octets
    if a == 10 or (a == 172 and 16 <= b <= 31) or (a == 192 and b == 168):
        return None  # RFC1918 private address: expected in evidence
    if a == 127 or a == 0 or a >= 224 or (a == 169 and b == 254):
        return None  # loopback, wildcard, multicast, link-local (IMDS)
    if (a, b, c) in {(192, 0, 2), (198, 51, 100), (203, 0, 113)}:
        return None  # RFC5737 documentation ranges
    tail = line[end:end + 2]
    if tail.startswith("-") and tail[1:2].isalpha():
        return None  # kernel/package version string, e.g. 6.6.87.2-microsoft
    return "public-ipv4"


def mask_value(value: str, keep: int = 2) -> str:
    v = value.strip().strip("\"'")
    if not v:
        return "''"
    return v[:keep] + "..." + f" (len {len(v)})"


def bucket_from_host(prefix: str) -> str | None:
    """Extract the bucket labels in front of the `s3` label of a hostname."""
    labels = prefix.split(".")
    for index, label in enumerate(labels):
        if label == "s3" or label.startswith("s3-"):
            return ".".join(labels[:index]) or None
    return None


# --------------------------------------------------------------------------
# Per-line checks
# --------------------------------------------------------------------------

def check_account_ids(line: str, display: str, line_no: int) -> list[Finding]:
    return [
        (display, line_no, "aws-account-id", m.group(0)[:4] + "*" * 8, "REVIEW")
        for m in ACCOUNT_ID_RE.finditer(line)
    ]


def check_ipv4(line: str, display: str, line_no: int) -> list[Finding]:
    findings: list[Finding] = []
    for m in IPV4_RE.finditer(line):
        octets = [int(g) for g in m.groups()]
        if any(o > 255 for o in octets):
            continue
        label = classify_ipv4(octets, line, m.end())
        if label is not None:
            masked = f"{octets[0]}.***.***.***"
            findings.append((display, line_no, label, masked, "REVIEW"))
    return findings


def check_x_amz(line: str, display: str, line_no: int) -> list[Finding]:
    findings: list[Finding] = []
    for m in X_AMZ_RE.finditer(line):
        key, value = m.group(1), m.group(2)
        verdict = "already-redacted" if is_placeholder_token(value) else "REVIEW"
        findings.append(
            (display, line_no, "x-amz-query", f"{key}={mask_value(value)}", verdict)
        )
    return findings


def check_bucket_hosts(line: str, display: str, line_no: int) -> list[Finding]:
    findings: list[Finding] = []
    for m in S3_DOMAIN_RE.finditer(line):
        bucket = bucket_from_host(m.group(1))
        if bucket is None or is_generic_bucket(bucket):
            continue
        findings.append((display, line_no, "s3-bucket-host", bucket[:3] + "***", "REVIEW"))
    return findings


def check_bucket_paths(line: str, display: str, line_no: int) -> list[Finding]:
    findings: list[Finding] = []
    for m in S3_PATH_RE.finditer(line):
        bucket = m.group(1)
        if not is_generic_bucket(bucket):
            findings.append(
                (display, line_no, "s3-bucket-path", bucket[:3] + "***", "REVIEW")
            )
    return findings


def check_private_keys(line: str, display: str, line_no: int) -> list[Finding]:
    return [
        (display, line_no, "private-key-header", "-----BEGIN *** PRIVATE KEY-----", "REVIEW")
        for _m in PRIVATE_KEY_RE.finditer(line)
    ]


def check_passwords(line: str, display: str, line_no: int) -> list[Finding]:
    findings: list[Finding] = []
    for m in PASSWORD_RE.finditer(line):
        value = m.group(3)
        verdict = "placeholder" if is_placeholder_token(value) else "REVIEW"
        findings.append(
            (display, line_no, "password-assignment", f"password={mask_value(value)}", verdict)
        )
    return findings


LINE_CHECKS = (
    check_account_ids,
    check_ipv4,
    check_x_amz,
    check_bucket_hosts,
    check_bucket_paths,
    check_private_keys,
    check_passwords,
)


# --------------------------------------------------------------------------
# File discovery and scanning
# --------------------------------------------------------------------------

def read_text_file(path: Path) -> str | None:
    """Return the decoded text, or None for binary/unreadable files."""
    try:
        data = path.read_bytes()
    except OSError:
        return None
    if path.suffix.lower() in BINARY_EXTENSIONS or b"\x00" in data[:8192]:
        return None
    return data.decode("utf-8", errors="replace")


def collect_targets(root: Path) -> list[Path]:
    targets: list[Path] = []
    evidence = root / "docs" / "07-verification" / "evidence"
    if evidence.is_dir():
        targets.extend(sorted(p for p in evidence.rglob("*") if p.is_file()))
    docs = root / "docs"
    if docs.is_dir():
        targets.extend(sorted(p for p in docs.rglob("*.md") if p.is_file()))
    seen: set[Path] = set()
    unique: list[Path] = []
    for path in targets:
        resolved = path.resolve()
        if resolved not in seen:
            seen.add(resolved)
            unique.append(path)
    return unique


def scan_text(text: str, display: str) -> list[Finding]:
    findings: list[Finding] = []
    for line_no, line in enumerate(text.splitlines(), 1):
        for check in LINE_CHECKS:
            findings.extend(check(line, display, line_no))
    return findings


def scan_targets(
    root: Path, out_path: Path | None
) -> tuple[list[Finding], int, int]:
    """Scan all targets; return findings plus scanned/skipped counters."""
    excluded = {Path(__file__).resolve()}
    if out_path is not None:
        excluded.add(out_path)
    findings: list[Finding] = []
    scanned = 0
    skipped = 0
    for path in collect_targets(root):
        if path.resolve() in excluded:
            skipped += 1
            continue
        text = read_text_file(path)
        if text is None:
            skipped += 1
            continue
        scanned += 1
        findings.extend(scan_text(text, str(path.relative_to(root))))
    findings.sort(key=lambda f: (f[0], f[1], f[2]))
    return findings, scanned, skipped


# --------------------------------------------------------------------------
# Report
# --------------------------------------------------------------------------

def count_table(title_a: str, title_b: str, counts: Counter) -> list[str]:
    lines = [f"| {title_a} | {title_b} |", "| --- | ---: |"]
    lines.extend(f"| {key} | {counts[key]} |" for key in sorted(counts))
    return lines


def build_report(findings: list[Finding], scanned: int, skipped: int) -> str:
    generated = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    lines = [
        "# Redaction audit - Milestone C package (#67)",
        "",
        f"- Generated: {generated}",
        "- Command: `python3 docs/07-verification/evidence/m3/67/scripts/redaction_audit.py`",
        "- Scope: `docs/07-verification/evidence/**` and `docs/**/*.md`",
        f"- Files scanned: {scanned} text files ({skipped} skipped: binary or this report)",
        "- Patterns: 12-digit AWS account ID (GUID-safe lookaround), non-RFC1918 IPv4, "
        "`X-Amz-Signature`/`X-Amz-Credential`, `amazonaws.com` bucket hostnames, "
        "private key headers, `password=` values",
        "",
        "## Findings",
        "",
    ]
    if findings:
        lines.append("```text")
        lines.extend(
            f"{file}:{line_no}  [{category}]  {masked}  -> {verdict}"
            for file, line_no, category, masked, verdict in findings
        )
        lines.append("```")
    else:
        lines.append("No hits.")
    lines.extend(["", "## Summary", ""])
    if findings:
        lines.extend(count_table("Category", "Hits", Counter(f[2] for f in findings)))
        lines.append("")
        lines.extend(count_table("Verdict", "Hits", Counter(f[4] for f in findings)))
        lines.append("")
    review = sum(1 for f in findings if f[4] == "REVIEW")
    lines.append(
        f"**RESULT: {'REVIEW' if review else 'PASS'}** "
        f"({review} hit(s) need human review, {len(findings)} total hit(s))"
    )
    lines.append("")
    return "\n".join(lines)


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path,
                        default=Path(__file__).resolve().parents[6],
                        help="repository root (default: inferred from this script)")
    parser.add_argument("--out", type=Path, default=None,
                        help="write the audit report to this file as well as stdout")
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    root = args.root.resolve()
    out_path = args.out.resolve() if args.out else None
    findings, scanned, skipped = scan_targets(root, out_path)
    report = build_report(findings, scanned, skipped)
    print(report)
    if out_path is not None:
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out_path.write_text(report)
    return 1 if any(f[4] == "REVIEW" for f in findings) else 0


if __name__ == "__main__":
    sys.exit(main())
