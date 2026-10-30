#!/usr/bin/env python3
"""Read-only structural inventory. Never read .env or arbitrary Dart contents."""

import argparse
import json
import re
from pathlib import Path


def inventory(root):
    pubspec = root / "pubspec.yaml"
    if not pubspec.is_file():
        raise ValueError("Expected a Flutter project containing pubspec.yaml")
    package = None
    dependencies = {}
    section = None
    for line in pubspec.read_text(encoding="utf-8").splitlines():
        match = re.fullmatch(r"name:\s*([a-z][a-z0-9_]*)\s*(?:#.*)?", line)
        if match:
            package = match.group(1)
        if line and not line[0].isspace() and not line.startswith("#"):
            section = line.split(":", 1)[0]
        if section in {"dependencies", "dev_dependencies"}:
            match = re.match(r"^  ([a-z][a-z0-9_]*):", line)
            if match:
                dependencies.setdefault(section, []).append(match.group(1))
    if "flutter" not in dependencies.get("dependencies", []):
        raise ValueError("pubspec.yaml does not declare a Flutter dependency")
    # List known layers only; do not walk caches, signing folders or .env files.
    candidates = [
        "lib/core", "lib/core/theme", "lib/core/widgets", "lib/constants",
        "lib/model", "lib/models", "lib/view", "lib/view/features", "lib/screens",
        "lib/view_model", "lib/provider", "lib/data/remote/network",
        "lib/data/remote", "lib/network", "lib/data/resources",
        "lib/core/services", "lib/data/local", "lib/data/offline",
        "lib/database_operations",
    ]
    entrypoints = sorted(p.name for p in (root / "lib").glob("main*.dart"))
    tests = sorted(str(p.relative_to(root)) for p in (root / "test").rglob("*_test.dart"))
    return {
        "package_name": package,
        "entrypoints": entrypoints,
        "layers_present": [p for p in candidates if (root / p).is_dir()],
        "dependency_names": dependencies,
        "test_files": tests,
        "notes": [
            "Informational inventory, not a conformance score.",
            "Dependency names do not establish runtime feature usage.",
            "Environment values and source contents were not read.",
        ],
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("project", type=Path)
    args = parser.parse_args()
    try:
        result = inventory(args.project.resolve())
    except (ValueError, OSError) as error:
        parser.exit(2, f"Inventory failed: {error}\n")
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
