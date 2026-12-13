#!/usr/bin/env python3
"""Regenerate AUTHORS.avatars from the public GitHub data.

AUTHORS deliberately carries only a commit count and a display name (the
author generator groups commits by account and keeps no personal address), so
the contributors page cannot tell whose picture belongs to whom from that file
alone. This maintenance script adds the missing half: for every name in
AUTHORS it resolves the GitHub account that authored those commits and writes
one line

    name=login=https://avatars.githubusercontent.com/u/<id>

Two public sources are combined:

  * repos/SalamLang/Salam/contributors returns login -> avatar_url for the
    people with commits on the default branch.
  * search/commits?q=repo:SalamLang/Salam+author-name:"<name>" returns the
    accounts behind a display name. AUTHORS names are normalised (one row can
    cover several raw author names), so this is the only reliable join.

A row is written only when the search yields exactly one distinct login. A
name shared by two people, or a name with no searchable commit, is skipped and
reported; the page then keeps initials for that contributor. Accounts that
were deleted or renamed resolve to a login whose avatar URL no longer exists;
such rows are dropped (or deleted by hand) rather than linking a dead image.

A failed request is *not* treated as "no commits": the file is left untouched
and the run stops, because a partial file would silently drop contributors.

The unauthenticated search API allows 10 requests per minute, so the script
waits between queries; set GITHUB_TOKEN to use authenticated quotas. This is a
maintenance step, not part of the website build: the output is committed next
to AUTHORS and must move with it when AUTHORS is regenerated.

Usage:
    python3 tools/ci/generate-contributors-avatars.py
    python3 tools/ci/generate-contributors-avatars.py AUTHORS AUTHORS.avatars
    python3 tools/ci/generate-contributors-avatars.py --json contributors.json
"""

import argparse
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

API = "https://api.github.com"
SLEEP = 6.0


def request(url, token=None):
    headers = {
        "User-Agent": "salamlang-website",
        "Accept": "application/vnd.github+json",
    }
    if token:
        headers["Authorization"] = "Bearer " + token
    with urllib.request.urlopen(urllib.request.Request(url, headers=headers), timeout=30) as response:
        return json.loads(response.read().decode("utf-8"))


def contributors():
    rows = []
    for page in range(1, 20):
        data = request("%s/repos/SalamLang/Salam/contributors?per_page=100&page=%d&anon=true" % (API, page))
        if not data:
            break
        rows.extend(data)
    return {row["login"]: (row.get("avatar_url") or "").replace("?v=4", "") for row in rows if row.get("login")}


def logins_for(name, token):
    query = urllib.parse.urlencode({"q": 'repo:SalamLang/Salam author-name:"%s"' % name, "per_page": 3})
    try:
        data = request("%s/search/commits?%s" % (API, query), token)
    except urllib.error.HTTPError as error:
        if error.code in (403, 429):
            sys.exit("GitHub API quota exhausted (%s); set GITHUB_TOKEN or raise --sleep" % error.code)
        return None
    except Exception:
        return None
    if not isinstance(data, dict):
        return set()
    found = set()
    for item in data.get("items") or []:
        if isinstance(item, dict) and item.get("author") and item["author"].get("login"):
            found.add(item["author"]["login"])
    return found


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("authors", nargs="?", default="AUTHORS")
    parser.add_argument("output", nargs="?", default="AUTHORS.avatars")
    parser.add_argument("--sleep", type=float, default=SLEEP)
    parser.add_argument("--json", default="", help="also write the resolved rows as a JSON array")
    args = parser.parse_args()

    token = os.environ.get("GITHUB_TOKEN") or None
    if token is None and args.sleep < 6.0:
        sys.exit("unauthenticated search allows 10 requests/minute; use --sleep=6 or set GITHUB_TOKEN")
    avatars = contributors()
    names = []
    with open(args.authors, encoding="utf-8") as handle:
        for line in handle:
            line = line.strip()
            if line:
                names.append(line.split(None, 1)[1].strip())

    rows = []
    skipped = []
    for name in names:
        found = logins_for(name, token)
        if found is None:
            sys.exit("GitHub API request failed for %s; AUTHORS.avatars left untouched" % name)
        if len(found) != 1:
            skipped.append((name, sorted(found)))
            continue
        login = found.pop()
        url = avatars.get(login)
        if not url:
            skipped.append((name, [login]))
            continue
        rows.append((name, login, url))
        time.sleep(args.sleep)

    rows.sort(key=lambda row: row[0].lower())
    with open(args.output, "w", encoding="utf-8") as handle:
        for name, login, url in rows:
            handle.write("%s=%s=%s\n" % (name, login, url))
    if args.json:
        with open(args.json, "w", encoding="utf-8") as handle:
            json.dump([{"name": name, "login": login, "avatar_url": url} for name, login, url in rows],
                      handle, ensure_ascii=False, indent=2)

    print("wrote %d rows to %s" % (len(rows), args.output))
    for name, logins in skipped:
        print("skipped %s (%s)" % (name, ", ".join(logins) or "no searchable commit"))
    return 0 if rows else 1


if __name__ == "__main__":
    sys.exit(main())
