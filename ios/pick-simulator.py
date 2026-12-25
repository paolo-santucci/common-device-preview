#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-only
"""Print the runtime and device type identifiers of the simulator to create.

Reads `xcrun simctl list runtimes --json` on stdin and takes the SDK version
of the selected Xcode. The runtime is the newest available iOS one that is
not newer than that SDK; the device is the highest-numbered plain iPhone it
supports ("iPhone 17", not a Pro, Plus, mini or special model), so the same
runner image always gives the same screen size.
"""

import json
import re
import sys


def version(text):
    return tuple(int(part) for part in text.split(".")[:2])


def pick(runtimes, sdk):
    usable = [
        runtime
        for runtime in runtimes
        if runtime.get("platform") == "iOS"
        and runtime.get("isAvailable")
        and version(runtime["version"]) <= version(sdk)
    ]
    for runtime in sorted(usable, key=lambda r: version(r["version"]), reverse=True):
        phones = [
            (int(match.group(1)), device["identifier"])
            for device in runtime.get("supportedDeviceTypes", [])
            if (match := re.fullmatch(r"iPhone (\d+)", device["name"]))
        ]
        if phones:
            return runtime["identifier"], max(phones)[1]
    return None


if __name__ == "__main__":
    choice = pick(json.load(sys.stdin)["runtimes"], sys.argv[1])
    if choice is None:
        sys.exit(f"device-preview: no iOS runtime for SDK {sys.argv[1]} with an iPhone")
    print(*choice)
