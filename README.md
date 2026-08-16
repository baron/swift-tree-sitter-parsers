# SwiftTreeSitterParsers

`SwiftTreeSitterParsers` is a standalone, source-vendored Swift package for
Tree-sitter core and Swift, JavaScript, TypeScript, Python, Rust, and Go grammar
parsers. It has no package dependencies and does not need network access to
build.

## Products

The package exports six C library products:

| Product | Language entry points |
| --- | --- |
| `CTreeSitter` | Tree-sitter C API from `tree_sitter/api.h` |
| `CTreeSitterSwift` | `swift_tree_sitter_swift` |
| `CTreeSitterJavaScriptTypeScript` | `swift_tree_sitter_javascript`, `swift_tree_sitter_typescript` |
| `CTreeSitterPython` | `swift_tree_sitter_python` |
| `CTreeSitterRust` | `swift_tree_sitter_rust` |
| `CTreeSitterGo` | `swift_tree_sitter_go` |

Import `CTreeSitter` together with the grammar product or products needed by the
consumer. The `swift_tree_sitter_` entry points return each grammar's opaque
`TSLanguage` pointer without making one C target depend on another.

The package requires Swift tools 6.2 or newer and uses Swift 6 language mode.
It is validated with Swift 6.3.3 on macOS arm64 and Linux arm64.

## Provenance and licenses

[`Config/ParserVersions.json`](Config/ParserVersions.json) is the authoritative
component manifest. It records only upstream identities: repository, tag, exact
full commit, commit-addressed source archive URL, archive SHA-256, target, and
license path for Tree-sitter core and every grammar.

[`Config/ParserVendorInventory.sha256`](Config/ParserVendorInventory.sha256) is
a sorted, closed inventory of every file under the six vendored source roots.
It includes package-owned public headers and entry-point shims as well as the
upstream core and generated grammar sources, so any source-byte change must be
intentional and recorded.

Complete upstream license texts are in [`Packaging/Licenses/`](Packaging/Licenses/)
and mapped to components in [`LICENSES.md`](LICENSES.md).

Run the deterministic local verifier from this directory:

```sh
python3 scripts/verify_parser_provenance.py
```

The verifier rejects missing or extra components, source files, license files,
metadata fields, unsorted inventory records, and digest mismatches.

## Build and test

```sh
swift build
swift test
```

The smoke suite imports and links every product, calls all six grammar entry
points, checks every generated grammar ABI against the vendored core's supported
ABI range, parses a representative source string for each language, and checks
the declared and on-disk source inventories.

## Updating vendored parsers

Parser updates are reviewable source changes, not an automated floating fetch.
Perform them in a clean worktree and do not overwrite provenance with tag-only
or branch-only references.

1. Choose the new upstream tag and resolve it to a full 40-character commit for
   Tree-sitter core and each grammar being changed.
2. Download each commit-addressed archive URL recorded by the intended
   `ParserVersions.json` entry. Compute and verify its SHA-256 before copying any
   files. Never generate or accept sources from an unpinned working tree.
3. Replace only the required upstream files under the matching `Sources/`
   target. Preserve the target's public `swift_tree_sitter_` header and shim
   unless an intentional API change is part of the update. JavaScript and
   TypeScript stay in the combined target so their shared scanner code has one
   owner.
4. Copy the complete upstream license text for every changed component into
   `Packaging/Licenses/`, even when the license identifier remains MIT.
5. Update all applicable fields in `Config/ParserVersions.json`: version, tag,
   commit, commit-addressed archive URL, archive SHA-256, language IDs, target,
   and license paths.
6. Regenerate the closed source inventory from the package root:

   ```sh
   find Sources/CTreeSitter Sources/CTreeSitterSwift \
     Sources/CTreeSitterJavaScriptTypeScript Sources/CTreeSitterPython \
     Sources/CTreeSitterRust Sources/CTreeSitterGo -type f -print0 \
     | LC_ALL=C sort -z \
     | xargs -0 shasum -a 256 \
     > Config/ParserVendorInventory.sha256
   ```

   On Linux, use `sha256sum` in place of `shasum -a 256`. Confirm the output
   format remains `<lowercase SHA-256><two spaces><relative path>`.
7. Run the provenance verifier, `swift build`, and `swift test` on macOS and in
   the official `swift:6.3.3` Linux image. Review the inventory and source diff
   before committing.

Do not edit generated `parser.c` or `scanner.c` files manually. Regenerate them
only with the exact upstream toolchain and inputs documented by that grammar,
then record the resulting source archive and digests as a new provenance set.
