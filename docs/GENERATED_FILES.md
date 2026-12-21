# Files and folders that Salam writes

This page lists what the `salam` command creates, where it puts it, and how to
move or delete it. Everything below is safe to remove: the compiler writes it
again the next time it is needed. Add the project folders to `.gitignore`;
`salam init` and `salam new` write that file for you.

## In your project

| Path                                         | Written by                                                        | What it is                                                                                                                                                                              |
| -------------------------------------------- | ----------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `<name>` (`<name>.exe` for a Windows target) | `salam build file.salam`                                          | The program, next to the source. `-o FILE` or `--output=FILE` picks another path.                                                                                                       |
| `.salam-build/`                              | every build and run                                               | Scratch folder: object cache and temporary files. `SALAM_BUILD_DIR` moves it. Builds of different entry files in one folder get their own subfolder, so they do not disturb each other. |
| `index.html`, `index.css`                    | `salam build --platform=web file.salam`                           | The page and its style sheet, next to the source (the name follows the entry file). `--inline` puts the style sheet inside the page, `-o FILE` names the page.                          |
| `dist/server`, `dist/public`                 | `salam build --platform=web --ssr`                                | The server-rendered site: the server program and the files it serves. `--ssr=DIR` writes to `DIR` instead of `dist`. Not on Windows.                                                    |
| `build/<platform>/`                          | `salam build --platform=android`, `ios` and the other app targets | The app project and its package. `-o DIR` picks another folder.                                                                                                                         |
| `salam.lock`                                 | `salam add`, `salam update`, `salam deps`                         | The exact versions, checksums and commits of the packages the project uses. Commit it.                                                                                                  |
| `doc.html`                                   | `salam doc`                                                       | The generated API document: `<dir>/doc.html`, or `<file-stem>.doc.html` next to a single file. `--output=FILE` picks the path.                                                          |

## Next to a build, only on request

| Option                                                                       | Result                                                                                         |
| ---------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------- |
| `--keep-temp`                                                                | Keeps the generated `.c`, `.h` and `.ll` files in the scratch folder instead of deleting them. |
| `--emit-c`                                                                   | Writes the generated C and stops.                                                              |
| `--emit-asm`                                                                 | Writes the machine code as assembly to `<module>.s`.                                           |
| `--openapi=FILE`, `--proto=FILE`, `--client=salam:DIR` and `--client=ts:DIR` | The OpenAPI document, the `.proto` file or a client of an API project.                         |

## In your home folder and caches

| Path                                                                                            | What it is                                                                                                                            |
| ----------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------- |
| `~/.salam/pkg/<module>@<version>/`                                                              | Downloaded packages. `SALAM_PKG` moves the whole folder. Each package folder has a `.salam-commit` file with the commit it came from. |
| `~/.salam/bin` (`SALAM_BIN`)                                                                    | Programs that `salam install` built. `salam uninstall` removes them.                                                                  |
| `.salam-release` in the install folder, `.salam-std` in the `std` folder                        | Receipts that record the installed release and the std commit that `salam update` fetched.                                            |
| `$SALAM_CACHE/salam/sysroots/` (else `$XDG_CACHE_HOME`, `%LOCALAPPDATA%`, `%TEMP%`, `~/.cache`) | Unpacked sysroots for cross builds. A `.salam-ok` file marks a finished one.                                                          |

## Cleaning up

- `salam deps clean-build` empties the package build cache.
- `salam deps clean` empties `~/.salam/pkg`; the next build downloads what `salam.lock` lists again.
- Deleting `.salam-build/` and `dist/` is always safe.

`salam fmt` reads an optional `.salamfmtignore` from the current folder; that
is a file you write, not one the compiler generates.
