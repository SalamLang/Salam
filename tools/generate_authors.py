#!/usr/bin/env python3
"""
Generate an AUTHORS file from Git history.

Features:
- Count commits per author.
- Support multiple local repositories.
- Discover repositories recursively.
- Ignore merge commits.
- Combine authors across repositories.
- Respect .mailmap using Git's %aN format.
- Exclude bot authors by default.
"""

import argparse
import subprocess
import sys
from collections import Counter
from pathlib import Path


def find_repositories(directory: Path) -> list[Path]:
    """Find Git repositories recursively."""
    repositories = []

    for current, dirs, _ in __import__("os").walk(directory):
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


def get_authors(repository: Path) -> Counter:
    """Count commits per unique author email."""
    result = subprocess.run(
        [
            "git",
            "-C",
            str(repository),
            "log",
            "--all",
            "--no-merges",
            "--format=%aE%x09%aN",
        ],
        capture_output=True,
        text=True,
        check=True,
    )

    authors = Counter()

    for line in result.stdout.splitlines():
        email, separator, name = line.partition("\t")

        if not separator:
            continue

        email = email.strip().lower()
        name = name.strip()

        if email:
            authors[email] += 1

    return authors


def generate_authors(
    repositories: list[Path],
    include_bots: bool = False,
) -> Counter:
    """Aggregate author commit counts across repositories."""
    authors = Counter()

    for repository in repositories:
        print(f"Processing: {repository}")

        try:
            repository_authors = get_authors(repository)
            authors.update(repository_authors)

        except subprocess.CalledProcessError as error:
            print(
                f"Warning: Could not read {repository}: {error}",
                file=sys.stderr,
            )

    if not include_bots:
        authors = Counter(
            {
                author: count
                for author, count in authors.items()
                if "bot" not in author.lower()
            }
        )

    return authors


def write_authors(authors: Counter, output: Path) -> None:
    """Write unique authors sorted by commit count."""
    sorted_authors = sorted(
        authors.items(),
        key=lambda item: (-item[1], item[0]),
    )

    with output.open("w", encoding="utf-8", newline="\n") as file:
        for email, count in sorted_authors:
            file.write(f"{count} {email}\n")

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

        # Resolve paths and remove duplicates.
        repositories = sorted({resolve_repository(path) for path in repositories})

        if not repositories:
            parser.error("No Git repositories found.")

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
