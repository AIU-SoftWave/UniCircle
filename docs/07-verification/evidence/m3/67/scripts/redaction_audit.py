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
from datetime import datetime, timezone
from pathlib import Path

# --------------------------------------------------------------------------
# Patterns
# --------------------------------------------------------------------------

ACCOUNT_ID_RE = re.compile(r"(?<![0-9a-fA-F-])\d{12}(?![0-9a-fA-F-])")
IPV4_RE = re.compile(r"(?<![\d.])(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})(?![\d.])")
X_AMZ_RE = re.compile(r"(?i)(X-Amz-(?:Signature|Credential))=([^&\s\"'`]*)")
BUCKET_HOST_RE = re.compile(
    r"(?i)([A-Za-z0-9._*<>${}-]+?)\.s3(?:[.-][a-z0-9-]+)*\.amazonaws\.com"
)
BUCKET_PATH_RE = re.compile(
    r"(?i)(?<![A-Za-z0-9.-])s3(?:[.-][a-z0-9-]+)*\.amazonaws\.com"
    r"/([A-Za-z0-9._<>${}*-]+)"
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
    if "REDACT" in upper or "CHANGEME" in upper or "CHANGE_ME" in upper:
        return True
    if "EXAMPLE" in upper or upper in {"NONE", "NULL", "TODO", "TBD"}:
        return True
    return False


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
    if tail[:1] == "-" and tail[1:2].isalpha():
        return None  # kernel/package version string, e.g. 6.6.87.2-microsoft
    return "public-ipv4"


def mask_ipv4(octets: list[int]) -> str:
    return f"{octets[0]}.***.***.***"


def mask_value(value: str, keep: int = 2) -> str:
    v = value.strip().strip("\"'")
    if not v:
        return "''"
    return v[:keep] + "..." + f" (len {len(v)})"


def scan_file(path: Path, display: Path) -> list[tuple[str, int, str, str, str]]:
    """Return (file, line_no, category, masked, verdict) tuples for one file."""
    try:
        data = path.read_bytes()
    except OSError:
        return []
    if path.suffix.lower() in BINARY_EXTENSIONS or b"\x00" in data[:8192]:
        return []
    text = data.decode("utf-8", errors="replace")
    findings: list[tuple[str, int, str, str, str]] = []

    for line_no, line in enumerate(text.splitlines(), 1):
        for m in ACCOUNT_ID_RE.finditer(line):
            value = m.group(0)
            findings.append(
                (str(display), line_no, "aws-account-id",
                 value[:4] + "*" * 8, "REVIEW")
            )

        for m in IPV4_RE.finditer(line):
            octets = [int(g) for g in m.groups()]
            if any(o > 255 for o in octets):
                continue
            label = classify_ipv4(octets, line, m.end())
            if label is None:
                continue
            findings.append(
                (str(display), line_no, label, mask_ipv4(octets), "REVIEW")
            )

        for m in X_AMZ_RE.finditer(line):
            key, value = m.group(1), m.group(2)
            placeholder = is_placeholder_token(value)
            findings.append(
                (str(display), line_no, "x-amz-query",
                 f"{key}={mask_value(value)}",
                 "already-redacted" if placeholder else "REVIEW")
            )

        for m in BUCKET_HOST_RE.finditer(line):
            host = m.group(1)
            if host.lower() in GENERIC_BUCKET_NAMES or is_placeholder_token(host):
                continue
            findings.append(
                (str(display), line_no, "s3-bucket-host",
                 host[:3] + "***", "REVIEW")
            )

        for m in BUCKET_PATH_RE.finditer(line):
            bucket = m.group(1)
            if bucket.lower() in GENERIC_BUCKET_NAMES or is_placeholder_token(bucket):
                continue
            findings.append(
                (str(display), line_no, "s3-bucket-path",
                 bucket[:3] + "***", "REVIEW")
            )

        for _m in PRIVATE_KEY_RE.finditer(line):
            findings.append(
                (str(display), line_no, "private-key-header",
                 "-----BEGIN *** PRIVATE KEY-----", "REVIEW")
            )

        for m in PASSWORD_RE.finditer(line):
            value = m.group(3)
            placeholder = is_placeholder_token(value)
            findings.append(
                (str(display), line_no, "password-assignment",
                 f"password={mask_value(value)}",
                 "placeholder" if placeholder else "REVIEW")
            )

    return findings


def collect_targets(root: Path) -> list[Path]:
    targets: list[Path] = []
    evidence = root / "docs" / "07-verification" / "evidence"
    if evidence.is_dir():
        targets.extend(sorted(p for p in evidence.rglob("*") if p.is_file()))
    docs = root / "docs"
    if docs.is_dir():
        targets.extend(sorted(p for p in docs.rglob("*.md") if p.is_file()))
    # de-duplicate while preserving order
    seen: set[Path] = set()
    unique: list[Path] = []
    for p in targets:
        rp = p.resolve()
        if rp not in seen:
            seen.add(rp)
            unique.append(p)
    return unique


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path,
                        default=Path(__file__).resolve().parents[6],
                        help="repository root (default: inferred from this script)")
    parser.add_argument("--out", type=Path, default=None,
                        help="write the audit report to this file as well as stdout")
    args = parser.parse_args()

    root = args.root.resolve()
    out_path = args.out.resolve() if args.out else None
    self_path = Path(__file__).resolve()
    generated = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    targets = collect_targets(root)
    scanned = 0
    skipped = 0
    findings: list[tuple[str, int, str, str, str]] = []

    for path in targets:
        if path.resolve() == self_path:
            skipped += 1
            continue
        if out_path is not None and path.resolve() == out_path:
            skipped += 1
            continue
        display = path.relative_to(root)
        result = scan_file(path, display)
        if result:
            findings.extend(result)
        # count as scanned only if it was text (scan_file returns [] for binary too,
        # so re-check cheaply for the summary)
        data = path.read_bytes()
        if path.suffix.lower() in BINARY_EXTENSIONS or b"\x00" in data[:8192]:
            skipped += 1
        else:
            scanned += 1

    findings.sort(key=lambda f: (f[0], f[1], f[2]))

    lines: list[str] = []
    lines.append("# Redaction audit - Milestone C package (#67)")
    lines.append("")
    lines.append(f"- Generated: {generated}")
    lines.append(f"- Command: `python3 docs/07-verification/evidence/m3/67/scripts/redaction_audit.py`")
    lines.append(f"- Scope: `docs/07-verification/evidence/**` and `docs/**/*.md`")
    lines.append(f"- Files scanned: {scanned} text files ({skipped} skipped: binary or this report)")
    lines.append("- Patterns: 12-digit AWS account ID (GUID-safe lookaround), "
                 "non-RFC1918 IPv4, `X-Amz-Signature`/`X-Amz-Credential`, "
                 "`amazonaws.com` bucket hostnames, private key headers, `password=` values")
    lines.append("")
    lines.append("## Findings")
    lines.append("")
    if findings:
        lines.append("```text")
        for file, line_no, category, masked, verdict in findings:
            lines.append(f"{file}:{line_no}  [{category}]  {masked}  -> {verdict}")
        lines.append("```")
    else:
        lines.append("No hits.")
    lines.append("")
    lines.append("## Summary")
    lines.append("")
    by_category: dict[str, int] = {}
    by_verdict: dict[str, int] = {}
    for _f, _ln, category, _m, verdict in findings:
        by_category[category] = by_category.get(category, 0) + 1
        by_verdict[verdict] = by_verdict.get(verdict, 0) + 1
    if findings:
        lines.append("| Category | Hits |")
        lines.append("| --- | ---: |")
        for category in sorted(by_category):
            lines.append(f"| {category} | {by_category[category]} |")
        lines.append("")
        lines.append("| Verdict | Hits |")
        lines.append("| --- | ---: |")
        for verdict in sorted(by_verdict):
            lines.append(f"| {verdict} | {by_verdict[verdict]} |")
    review = by_verdict.get("REVIEW", 0)
    lines.append("")
    lines.append(f"**RESULT: {'REVIEW' if review else 'PASS'}** "
                 f"({review} hit(s) need human review, {len(findings)} total hit(s))")
    lines.append("")

    report = "\n".join(lines)
    print(report)
    if out_path is not None:
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out_path.write_text(report)

    return 1 if review else 0


if __name__ == "__main__":
    sys.exit(main())
