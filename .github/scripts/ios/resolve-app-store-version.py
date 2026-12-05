#!/usr/bin/env python3
"""Reuse the newest iOS draft or next patch, without going below the project version."""
import json
import re
import sys


def components(value):
    if not re.fullmatch(r"[0-9]+\.[0-9]+(?:\.[0-9]+)?", value):
        raise ValueError(f"Invalid App Store version: {value}")
    parts = tuple(map(int, value.split(".")))
    return parts + (0,) * (3 - len(parts))


def resolve(payload, project_version=None):
    versions = []
    for item in payload["data"]:
        attributes = item["attributes"]
        if attributes["platform"] != "IOS":
            continue
        value = attributes["versionString"]
        parts = components(value)
        state = attributes.get("appVersionState") or attributes.get("appStoreState")
        if not state:
            raise ValueError(f"Missing App Store state for {value}")
        versions.append((parts, state))
    if not versions:
        raise ValueError("Create an iOS App Store version before uploading a build")
    (major, minor, patch), state = max(versions)
    if state in {"READY_FOR_DISTRIBUTION", "READY_FOR_SALE", "REPLACED_WITH_NEW_VERSION",
                 "REMOVED_FROM_SALE", "DEVELOPER_REMOVED_FROM_SALE"}:
        patch += 1
    if project_version is not None:
        major, minor, patch = max((major, minor, patch), components(project_version))
    return f"{major}.{minor}.{patch}"


if __name__ == "__main__":
    try:
        print(resolve(json.load(sys.stdin), sys.argv[1] if len(sys.argv) > 1 else None))
    except (KeyError, TypeError, ValueError) as error:
        sys.exit(f"Cannot resolve App Store version: {error}")
