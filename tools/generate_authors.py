#!/usr/bin/env python3
"""
Generate an AUTHORS file from Git history.

Features:
- Count commits per author email.
- Display author names instead of emails.
- Merge identities with the same email.
- Support multiple local repositories.
- Discover repositories recursively.
- Ignore merge commits.
- Respect .mailmap.
- Exclude bot authors by default.
"""

import argparse
import os
import subprocess
import sys
from collections import Counter, defaultdict
from pathlib import Path


def find_repositories(directory: Path) -> list[Path]:
    """Find Git repositories recursively."""
    repositories = []

    for current, dirs, _ in os.walk(directory):
        current_path = Path(current)

        if (current_path / ".git").exists():
            repositories.append(current_path)
            dirs.clear()

    return repositories


def resolve_repository(path: Path) -> Path:
    """Resolve a path to its Git repository root."""
    result = subprocess.run(
        ["git", "-C", str(path), "rev-parse", "--show-toplevel"],
        capture_output=True,
        text=True,
    )

    if result.returncode != 0:
        raise ValueError(f"Not a Git repository: {path}")

    return Path(result.stdout.strip()).resolve()


def get_authors(repository: Path) -> list[tuple[str, str]]:
    """Get canonical author email and display name from Git history."""
    result = subprocess.run(
        [
            "git",
            "-C",
            str(repository),
            "log",
            "--all",
            "--no-merges",
            "--use-mailmap",
            "--format=%aE%x09%aN",
        ],
        capture_output=True,
        text=True,
        check=True,
    )

    authors = []

    for line in result.stdout.splitlines():
        email, separator, name = line.partition("\t")

        if not separator:
            continue

        email = email.strip().lower()
        name = name.strip()

        if email and name:
            authors.append((email, name))

    return authors


def generate_authors(
    repositories: list[Path],
    include_bots: bool = False,
) -> Counter:
    """Aggregate commits by email and select one display name per author."""

    commit_counts = Counter()
    name_counts = defaultdict(Counter)

    for repository in repositories:
        print(f"Processing: {repository}")

        try:
            for email, name in get_authors(repository):
                commit_counts[email] += 1
                name_counts[email][name] += 1

        except subprocess.CalledProcessError as error:
            print(
                f"Warning: Could not read {repository}: {error}",
                file=sys.stderr,
            )

    authors = Counter()

    for email, count in commit_counts.items():
        # Select the most frequently used name for this email.
        display_name = sorted(
            name_counts[email].items(),
            key=lambda item: (-item[1], item[0].casefold()),
        )[0][0]

        if not include_bots and "bot" in display_name.casefold():
            continue

        authors[display_name] += count

    return authors


def write_authors(authors: Counter, output: Path) -> None:
    """Write authors sorted by commit count."""
    sorted_authors = sorted(
        authors.items(),
        key=lambda item: (-item[1], item[0].casefold()),
    )

    with output.open("w", encoding="utf-8", newline="\n") as file:
        for name, count in sorted_authors:
            file.write(f"{count} {name}\n")

    print(f"\nGenerated: {output}")
    print(f"Total authors: {len(authors)}")
    print(f"Total commits: {sum(authors.values())}")


def main():
    parser = argparse.ArgumentParser(
        description="Generate an AUTHORS file from Git history."
    )

    parser.add_argument(
        "--repo",
        action="append",
        type=Path,
        default=[],
        help="Git repository path. Can be specified multiple times.",
    )

    parser.add_argument(
        "--repos-dir",
        type=Path,
        help="Discover all Git repositories inside this directory.",
    )

    parser.add_argument(
        "-o",
        "--output",
        type=Path,
        default=Path("AUTHORS"),
        help="Output file (default: AUTHORS).",
    )

    parser.add_argument(
        "--include-bots",
        action="store_true",
        help="Include bot authors.",
    )

    args = parser.parse_args()

    try:
        repositories = list(args.repo)

        if args.repos_dir:
            repositories.extend(find_repositories(args.repos_dir))

        if not repositories:
            repositories = [Path.cwd()]

        repositories = sorted({resolve_repository(path) for path in repositories})

        authors = generate_authors(
            repositories,
            include_bots=args.include_bots,
        )

        write_authors(authors, args.output)

    except (ValueError, subprocess.CalledProcessError, OSError) as error:
        print(f"Error: {error}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
