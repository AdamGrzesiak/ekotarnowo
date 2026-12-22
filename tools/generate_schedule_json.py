#!/usr/bin/env python3
"""
EkoTarnowo – Generator & Validator for remote OTA `schedule.json`.

Usage:
  # 1. Export current verified 2026 schedule from Dart/bundled data to hosting/schedule.json:
  python3 tools/generate_schedule_json.py --validate hosting/schedule.json

  # 2. Bump version & attach a TP-KOM holiday/service announcement:
  python3 tools/generate_schedule_json.py \
      --input hosting/schedule.json \
      --output hosting/schedule.json \
      --bump-version 2026.2 \
      --announce-title "Uwaga: okres świąteczny" \
      --announce-body "Sprawdź przesunięte terminy odbioru w grudniu." \
      --announce-severity warning \
      --announce-expires 2026-12-31
"""
import argparse
import datetime
import json
import sys
from pathlib import Path


def validate_dataset(data: dict) -> list[str]:
    errors: list[str] = []
    if data.get("schemaVersion") != 1:
        errors.append(f"schemaVersion must be 1, got {data.get('schemaVersion')}")

    year = data.get("year")
    if not isinstance(year, int) or year < 2025 or year > 2100:
        errors.append(f"Invalid year: {year}")

    if not data.get("version"):
        errors.append("Missing version string (e.g. '2026.1')")

    for table_name in ("t1Mixed", "t2Segregated", "t2Bio", "t2Trees"):
        tbl = data.get(table_name)
        if not isinstance(tbl, dict) or not tbl:
            errors.append(f"Missing or empty table: {table_name}")
            continue
        for key, months in tbl.items():
            if not isinstance(months, list) or len(months) != 12:
                errors.append(f"{table_name}.{key} must contain exactly 12 month arrays")
                continue
            for m_idx, days in enumerate(months, start=1):
                for d in days:
                    try:
                        datetime.date(year, m_idx, int(d))
                    except Exception as exc:
                        errors.append(f"Invalid date in {table_name}.{key} M{m_idx}: {d} ({exc})")

    t3 = data.get("t3Bulky", {})
    if not isinstance(t3, dict) or not t3:
        errors.append("Missing or empty t3Bulky")
    else:
        for key, dates in t3.items():
            for iso in dates:
                try:
                    datetime.date.fromisoformat(iso)
                except Exception as exc:
                    errors.append(f"Invalid ISO date in t3Bulky.{key}: {iso} ({exc})")

    locations = data.get("locations", [])
    if not isinstance(locations, list) or not locations:
        errors.append("Missing or empty locations list")
    else:
        t1_keys = set(data.get("t1Mixed", {}).keys())
        t2_keys = set(data.get("t2Segregated", {}).keys())
        t3_keys = set(t3.keys())
        for loc in locations:
            if loc.get("t1Key") not in t1_keys:
                errors.append(f"Location {loc.get('id')} references unknown t1Key {loc.get('t1Key')}")
            if loc.get("t2Key") and loc["t2Key"] not in t2_keys:
                errors.append(f"Location {loc.get('id')} references unknown t2Key {loc['t2Key']}")
            for k3 in loc.get("t3Keys", []):
                if k3 not in t3_keys:
                    errors.append(f"Location {loc.get('id')} references unknown t3Key {k3}")

    return errors


def main() -> int:
    parser = argparse.ArgumentParser(description="Validate or update EkoTarnowo schedule.json")
    parser.add_argument("--input", type=Path, help="Input schedule.json path")
    parser.add_argument("--output", type=Path, help="Output schedule.json path")
    parser.add_argument("--validate", type=Path, help="Validate an existing schedule.json file")
    parser.add_argument("--bump-version", help="New version string, e.g. 2026.2 or 2027.1")
    parser.add_argument("--year", type=int, help="Override schedule year")
    parser.add_argument("--source-url", help="Official TP-KOM schedule URL")
    parser.add_argument("--announce-title", help="Add an announcement banner title")
    parser.add_argument("--announce-body", help="Announcement banner body")
    parser.add_argument("--announce-severity", choices=["info", "warning"], default="info")
    parser.add_argument("--announce-expires", help="Announcement expiry YYYY-MM-DD")
    parser.add_argument("--clear-announcements", action="store_true")
    args = parser.parse_args()

    if args.validate:
        data = json.loads(args.validate.read_text(encoding="utf-8"))
        errs = validate_dataset(data)
        if errs:
            print("VALIDATION FAILED:", file=sys.stderr)
            for e in errs:
                print(f"  - {e}", file=sys.stderr)
            return 1
        print(
            f"OK: {args.validate} is valid (version={data['version']}, "
            f"year={data['year']}, locations={len(data['locations'])}, "
            f"announcements={len(data.get('announcements', []))})"
        )
        return 0

    if not args.input or not args.output:
        parser.error("Provide either --validate <file> or both --input and --output")

    data = json.loads(args.input.read_text(encoding="utf-8"))
    if args.bump_version:
        data["version"] = args.bump_version
    if args.year:
        data["year"] = args.year
    if args.source_url:
        data["sourceUrl"] = args.source_url
    data["updatedAt"] = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    if args.clear_announcements:
        data["announcements"] = []
    if args.announce_title and args.announce_body:
        anns = data.setdefault("announcements", [])
        ann = {
            "id": f"ann-{int(datetime.datetime.now(datetime.timezone.utc).timestamp())}",
            "title": args.announce_title,
            "body": args.announce_body,
            "severity": args.announce_severity,
        }
        if args.announce_expires:
            ann["expiresAt"] = args.announce_expires
        anns.append(ann)

    errs = validate_dataset(data)
    if errs:
        print("REFUSING TO WRITE INVALID SCHEDULE:", file=sys.stderr)
        for e in errs:
            print(f"  - {e}", file=sys.stderr)
        return 1

    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote validated schedule.json -> {args.output} (version={data['version']})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
