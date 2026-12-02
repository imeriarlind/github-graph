#!/usr/bin/env python3
"""Fetch a GitHub contribution graph for the desktop widget and the lock screen.

Writes ~/.cache/github-graph/data.json (weeks of levels and counts). Both the Quickshell
desktop widget (quickshell/shell.qml) and the lock-screen graph (quickshell/LockGraph.qml)
read it and draw it themselves, so colours and theme are handled there.

Config: ~/.config/github-graph/config.toml (see config.example.toml), or $GH_GRAPH_CONFIG.
Run by the github-graph.timer user service every 3 hours, and by the widget's Refresh button.
"""
import argparse
import datetime as dt
import json
import os
import re
import sys
import tomllib
import urllib.error
import urllib.request
from pathlib import Path

CONFIG_HOME = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config"))
CONFIG_PATH = Path(os.environ.get("GH_GRAPH_CONFIG", CONFIG_HOME / "github-graph" / "config.toml"))
USER_AGENT = "github-graph (+https://github.com/imeriarlind/github-graph)"
CACHE_DIR = Path.home() / ".cache" / "github-graph"
DATA_PATH = CACHE_DIR / "data.json"

GRAPHQL_QUERY = """
query($login: String!) {
  user(login: $login) {
    contributionsCollection {
      contributionCalendar {
        weeks { contributionDays { date contributionLevel contributionCount } }
      }
    }
  }
}
"""
LEVEL_INDEX = {"NONE": 0, "FIRST_QUARTILE": 1, "SECOND_QUARTILE": 2,
               "THIRD_QUARTILE": 3, "FOURTH_QUARTILE": 4}

# ---------------------------------------------------------------- config & settings

def load_config():
    if not CONFIG_PATH.exists():
        sys.exit(f"Config not found: {CONFIG_PATH}\n"
                 "Create it with: username = \"your-github-login\" (see config.example.toml)")
    with open(CONFIG_PATH, "rb") as f:
        return tomllib.load(f)


def read_token(cfg):
    token = os.environ.get("GITHUB_TOKEN")
    if not token and cfg.get("token_file"):
        token_file = Path(cfg["token_file"]).expanduser()
        if token_file.exists():
            token = token_file.read_text().strip()
    return token or None


# ---------------------------------------------------------------- fetching

def http(url, data=None, headers=None):
    """GET (or POST when data is given) and return (status, body text). Network errors exit."""
    req = urllib.request.Request(url, data=data, headers={"User-Agent": USER_AGENT, **(headers or {})})
    try:
        with urllib.request.urlopen(req, timeout=20) as resp:
            return resp.status, resp.read().decode("utf-8", "replace")
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode("utf-8", "replace")
    except (urllib.error.URLError, TimeoutError) as e:
        sys.exit(f"Could not reach GitHub: {e}")


def fetch_days_graphql(username, token):
    status, body = http(
        "https://api.github.com/graphql",
        data=json.dumps({"query": GRAPHQL_QUERY, "variables": {"login": username}}).encode(),
        headers={"Authorization": f"bearer {token}", "Content-Type": "application/json"},
    )
    if status != 200:
        sys.exit(f"GitHub API returned HTTP {status} (is the token valid?)")
    payload = json.loads(body)
    if payload.get("errors"):
        sys.exit(f"GitHub API error: {json.dumps(payload['errors'])}")
    user = payload["data"]["user"]
    if user is None:
        sys.exit(f"GitHub user not found: {username}")
    weeks = user["contributionsCollection"]["contributionCalendar"]["weeks"]
    return [(d["date"], LEVEL_INDEX[d["contributionLevel"]], d["contributionCount"])
            for w in weeks for d in w["contributionDays"]]


TD_RE = re.compile(r"<td\b[^>]*>")
TOOLTIP_RE = re.compile(r'<tool-tip\b[^>]*\bfor="([^"]+)"[^>]*>([^<]*)</tool-tip>')


def fetch_days_public(username):
    status, html = http(f"https://github.com/users/{username}/contributions")
    if status == 404:
        sys.exit(f"GitHub user not found: {username}")
    if status != 200:
        sys.exit(f"GitHub returned HTTP {status} for the contributions page")

    # Tooltips carry the counts: "3 contributions on December 7th." / "No contributions on ..."
    counts = {}
    for cell_id, label in TOOLTIP_RE.findall(html):
        match = re.match(r"\s*(\d+)", label)
        counts[cell_id] = int(match.group(1)) if match else 0

    days = []
    for tag in TD_RE.findall(html):
        if "ContributionCalendar-day" not in tag:
            continue
        date = re.search(r'data-date="([\d-]+)"', tag)
        level = re.search(r'data-level="(\d)"', tag)
        cell_id = re.search(r'\bid="([^"]+)"', tag)
        if date and level:
            count = counts.get(cell_id.group(1), 0) if cell_id else 0
            days.append((date.group(1), int(level.group(1)), count))
    if not days:
        sys.exit("No contribution days found on the public contributions page")
    return days


def to_grid(days):
    """Week columns of 7 days, Sunday first. Days outside the range have count -1."""
    parsed = [(dt.date.fromisoformat(d), lvl, cnt) for d, lvl, cnt in days]
    first = min(d for d, _, _ in parsed)
    start = first - dt.timedelta(days=(first.weekday() + 1) % 7)  # Sunday on or before
    cols = max((d - start).days // 7 for d, _, _ in parsed) + 1
    levels = [[0] * 7 for _ in range(cols)]
    counts = [[-1] * 7 for _ in range(cols)]
    for d, lvl, cnt in parsed:
        offset = (d - start).days
        levels[offset // 7][offset % 7] = lvl
        counts[offset // 7][offset % 7] = cnt
    return start, levels, counts


# ---------------------------------------------------------------- main

def main():
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.parse_args()
    CACHE_DIR.mkdir(parents=True, exist_ok=True)

    cfg = load_config()
    username = cfg.get("username")
    if not username or username == "your-github-username":
        sys.exit("Set `username` in config.toml to your GitHub login")

    token = read_token(cfg)
    days = fetch_days_graphql(username, token) if token else fetch_days_public(username)
    start, levels, counts = to_grid(days)
    data = {
        "username": username,
        "start": start.isoformat(),
        "levels": levels,
        "counts": counts,
        "total": sum(c for _, _, c in days),
        "updated": dt.datetime.now().isoformat(timespec="seconds"),
    }
    tmp = DATA_PATH.with_suffix(".tmp")
    tmp.write_text(json.dumps(data))
    tmp.replace(DATA_PATH)  # atomic, so the widget never reads half a file
    print(f"{username}: {data['total']} contributions, {len(levels)} weeks -> {DATA_PATH}")


if __name__ == "__main__":
    main()
