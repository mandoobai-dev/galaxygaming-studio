#!/usr/bin/env python3
"""بوابة اختبارات CI الحاجبة بصدق.

يشغّل `flutter test --machine` ويقارن الفشل بقائمة صريحة موثقة في
test/known_failures.txt (فشل سابق معروف: goldens وواجهات). أي فشل
جديد خارج القائمة يُسقط CI، وفشل معروف صار ينجح يُذكر كقائمة قديمة
تحتاج تنظيفًا دون إسقاط البناء. لا `|| true` ولا إخفاء.
"""
import json
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
KNOWN_FILE = ROOT / "test" / "known_failures.txt"


def load_known():
    known = set()
    for line in KNOWN_FILE.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if line and not line.startswith("#"):
            known.add(line)
    return known


def parse_events(lines):
    suites, tests, done = {}, {}, {}
    for line in lines:
        line = line.strip()
        if not line.startswith("{"):
            continue
        try:
            event = json.loads(line)
        except json.JSONDecodeError:
            continue
        kind = event.get("type")
        if kind == "suite":
            suites[event["suite"]["id"]] = event["suite"]["path"]
        elif kind == "testStart":
            test = event["test"]
            tests[test["id"]] = (test.get("suiteID"), test["name"])
        elif kind == "testDone":
            done[event["testID"]] = event
    passed, failed, skipped = set(), set(), 0
    for test_id, event in done.items():
        if event.get("hidden"):
            continue
        suite_id, name = tests.get(test_id, (None, "?"))
        base = pathlib.Path(suites.get(suite_id, "?")).name
        identity = f"{base}: {name}"
        if event.get("skipped"):
            skipped += 1
        elif event.get("result") == "success":
            passed.add(identity)
        else:
            failed.add(identity)
    return passed, failed, skipped


def main():
    known = load_known()
    proc = subprocess.run(
        ["flutter", "test", "--machine"],
        cwd=ROOT,
        capture_output=True,
        text=True,
    )
    passed, failed, skipped = parse_events(proc.stdout.splitlines())
    if not passed and not failed:
        print("CI gate: flutter test produced no results", file=sys.stderr)
        print(proc.stdout[-4000:], file=sys.stderr)
        print(proc.stderr[-4000:], file=sys.stderr)
        return 1
    new_failures = sorted(failed - known)
    known_failures = sorted(failed & known)
    stale = sorted(known & passed)
    print(
        f"CI gate: {len(passed)} passed, {len(failed)} failed "
        f"({len(known_failures)} known, {len(new_failures)} new), "
        f"{skipped} skipped"
    )
    for name in known_failures:
        print(f"  known failure: {name}")
    for name in stale:
        print(f"  ::warning::known failure now passes, remove from list: {name}")
    if new_failures:
        for name in new_failures:
            print(f"  ::error::new test failure: {name}")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
