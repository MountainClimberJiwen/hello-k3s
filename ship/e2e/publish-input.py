#!/usr/bin/env python3
"""Build the JSON input for `openship git publish`: one patch on top of hello-k3s main.

Usage:
  publish-input.py --title "Add hello" ship/apps/demo/dev/hello/values.yaml=./values.yaml ... > input.json
  publish-input.py --title "Remove hello" --delete ship/apps/demo/dev/hello/values.yaml ... > input.json

Each REPO_PATH=LOCAL_FILE replaces REPO_PATH with the local file's full content.
The base commit is the current main, so the PR applies exactly to what Argo CD syncs.
"""
import argparse
import json
import pathlib
import subprocess
import sys
import uuid

OWNER, REPO, BRANCH = "MountainClimberJiwen", "hello-k3s", "main"

parser = argparse.ArgumentParser()
parser.add_argument("--title", required=True)
parser.add_argument("--description", default="")
parser.add_argument("--delete", action="append", default=[], metavar="REPO_PATH")
parser.add_argument("files", nargs="*", metavar="REPO_PATH=LOCAL_FILE")
args = parser.parse_args()
if not args.files and not args.delete:
    parser.error("give at least one file to write or delete")

remote = f"https://github.com/{OWNER}/{REPO}.git"
out = subprocess.run(["git", "ls-remote", remote, f"refs/heads/{BRANCH}"],
                     check=True, capture_output=True, text=True).stdout.split()
if not out:
    sys.exit(f"cannot resolve {BRANCH} on {remote}")

files = []
for spec in args.files:
    path, _, local = spec.partition("=")
    if not local:
        parser.error(f"expected REPO_PATH=LOCAL_FILE, got {spec!r}")
    files.append({"path": path, "content": pathlib.Path(local).read_text()})
files += [{"path": path, "delete": True} for path in args.delete]

json.dump({
    "provider": "github",
    "owner": OWNER,
    "repo": REPO,
    "requestId": f"ship-{uuid.uuid4().hex}",
    "pullRequest": True,
    "patch": {
        "baseBranch": BRANCH,
        "baseSha": out[0],
        "title": args.title,
        "description": args.description,
        "files": files,
    },
}, sys.stdout, indent=2)
print()
