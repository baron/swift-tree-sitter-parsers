#!/usr/bin/env python3

import hashlib
import json
import pathlib
import re


ROOT = pathlib.Path(__file__).resolve().parent.parent
CONFIG_PATH = ROOT / "Config/ParserVersions.json"
INVENTORY_PATH = pathlib.PurePosixPath("Config/ParserVendorInventory.sha256")
EXPECTED_DOCUMENT_KEYS = {
    "schemaVersion",
    "packageVersion",
    "vendorInventory",
    "core",
    "grammars",
}
EXPECTED_GRAMMARS = {
    "swift": {
        "target": "CTreeSitterSwift",
        "languageIDs": ["swift"],
        "licenses": ["tree-sitter-swift-MIT.txt"],
        "repositories": ["https://github.com/alex-pinkus/tree-sitter-swift"],
    },
    "javascript-typescript": {
        "target": "CTreeSitterJavaScriptTypeScript",
        "languageIDs": ["javascript", "typescript"],
        "licenses": [
            "tree-sitter-javascript-MIT.txt",
            "tree-sitter-typescript-MIT.txt",
        ],
        "repositories": [
            "https://github.com/tree-sitter/tree-sitter-javascript",
            "https://github.com/tree-sitter/tree-sitter-typescript",
        ],
    },
    "python": {
        "target": "CTreeSitterPython",
        "languageIDs": ["python"],
        "licenses": ["tree-sitter-python-MIT.txt"],
        "repositories": ["https://github.com/tree-sitter/tree-sitter-python"],
    },
    "rust": {
        "target": "CTreeSitterRust",
        "languageIDs": ["rust"],
        "licenses": ["tree-sitter-rust-MIT.txt"],
        "repositories": ["https://github.com/tree-sitter/tree-sitter-rust"],
    },
    "go": {
        "target": "CTreeSitterGo",
        "languageIDs": ["go"],
        "licenses": ["tree-sitter-go-MIT.txt"],
        "repositories": ["https://github.com/tree-sitter/tree-sitter-go"],
    },
}
EXPECTED_LICENSES = {
    "tree-sitter-core-MIT.txt",
    "tree-sitter-go-MIT.txt",
    "tree-sitter-javascript-MIT.txt",
    "tree-sitter-python-MIT.txt",
    "tree-sitter-rust-MIT.txt",
    "tree-sitter-swift-MIT.txt",
    "tree-sitter-typescript-MIT.txt",
}
VENDOR_ROOTS = (
    "Sources/CTreeSitter",
    "Sources/CTreeSitterSwift",
    "Sources/CTreeSitterJavaScriptTypeScript",
    "Sources/CTreeSitterPython",
    "Sources/CTreeSitterRust",
    "Sources/CTreeSitterGo",
)


def fail(message: str) -> None:
    raise SystemExit(f"parser provenance: {message}")


def require_nonempty_string(value: object, field: str) -> str:
    if not isinstance(value, str) or not value:
        fail(f"{field} must be a non-empty string")
    return value


def require_digest(value: object, field: str) -> str:
    if not isinstance(value, str) or re.fullmatch(r"[0-9a-f]{64}", value) is None:
        fail(f"{field} must be a lowercase SHA-256")
    return value


def require_commit(value: object, field: str) -> str:
    if not isinstance(value, str) or re.fullmatch(r"[0-9a-f]{40}", value) is None:
        fail(f"{field} must be a full commit SHA")
    return value


def load_json() -> dict[str, object]:
    try:
        document = json.loads(CONFIG_PATH.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        fail(f"cannot read {CONFIG_PATH.relative_to(ROOT)}: {error}")
    if not isinstance(document, dict):
        fail("ParserVersions.json must contain an object")
    return document


def validate_source(source: object, field: str, expected_repository: str) -> None:
    if not isinstance(source, dict):
        fail(f"{field} must be an object")
    repository = require_nonempty_string(source.get("repository"), f"{field}.repository")
    if repository != expected_repository:
        fail(f"{field}.repository must be {expected_repository}")
    require_nonempty_string(source.get("tag"), f"{field}.tag")
    commit = require_commit(source.get("commit"), f"{field}.commit")
    require_digest(source.get("sourceArchiveSHA256"), f"{field}.sourceArchiveSHA256")
    expected_archive = repository.replace(
        "https://github.com/", "https://codeload.github.com/"
    ) + f"/tar.gz/{commit}"
    if source.get("sourceArchiveURL") != expected_archive:
        fail(f"{field}.sourceArchiveURL must be commit-addressed upstream codeload")


def validate_provenance(document: dict[str, object]) -> None:
    if set(document) != EXPECTED_DOCUMENT_KEYS:
        fail("ParserVersions.json top-level fields differ from schema 3")
    if document.get("schemaVersion") != 3:
        fail("unsupported schemaVersion")
    require_nonempty_string(document.get("packageVersion"), "packageVersion")
    if document.get("vendorInventory") != INVENTORY_PATH.as_posix():
        fail(f"vendorInventory must be {INVENTORY_PATH}")


    core = document.get("core")
    if not isinstance(core, dict) or core.get("target") != "CTreeSitter":
        fail("core target must be CTreeSitter")
    if core.get("id") != "tree-sitter" or core.get("license") != "MIT":
        fail("core identity and MIT license must be explicit")
    if core.get("repository") != "https://github.com/tree-sitter/tree-sitter":
        fail("core repository must be the upstream tree-sitter repository")
    require_nonempty_string(core.get("version"), "core.version")
    validate_source(core, "core", "https://github.com/tree-sitter/tree-sitter")
    if core.get("licenseFile") != "Packaging/Licenses/tree-sitter-core-MIT.txt":
        fail("core licenseFile must name the packaged upstream MIT license")

    grammars = document.get("grammars")
    if not isinstance(grammars, list):
        fail("grammars must be an array")
    if any(not isinstance(item, dict) for item in grammars):
        fail("each grammar must be an object")
    by_id = {item.get("id"): item for item in grammars}
    if len(by_id) != len(grammars) or set(by_id) != set(EXPECTED_GRAMMARS):
        fail("grammar inventory must contain exactly Swift, JavaScript/TypeScript, Python, Rust, and Go")

    for grammar_id, expected in EXPECTED_GRAMMARS.items():
        grammar = by_id[grammar_id]
        if grammar.get("target") != expected["target"]:
            fail(f"{grammar_id} target must be {expected['target']}")
        if grammar.get("languageIDs") != expected["languageIDs"]:
            fail(f"{grammar_id} languageIDs differ from the closed inventory")
        if grammar.get("license") != "MIT":
            fail(f"{grammar_id} license must be explicitly recorded as MIT")
        require_nonempty_string(grammar.get("version"), f"{grammar_id}.version")
        expected_license_paths = [
            f"Packaging/Licenses/{name}" for name in expected["licenses"]
        ]
        if grammar.get("licenseFiles") != expected_license_paths:
            fail(f"{grammar_id} licenseFiles differ from the closed inventory")
        sources = grammar.get("sources")
        if not isinstance(sources, list) or len(sources) != len(expected["repositories"]):
            fail(f"{grammar_id} source count differs from the closed inventory")
        for index, (source, repository) in enumerate(
            zip(sources, expected["repositories"], strict=True)
        ):
            validate_source(source, f"{grammar_id}.sources[{index}]", repository)

    license_root = ROOT / "Packaging/Licenses"
    license_files = {path.name for path in license_root.iterdir() if path.is_file()}
    if license_files != EXPECTED_LICENSES:
        fail("Packaging/Licenses differs from the closed parser license inventory")
    for license_name in EXPECTED_LICENSES:
        text = (license_root / license_name).read_text(encoding="utf-8")
        if "permission is hereby granted" not in text.lower():
            fail(f"license text is not the complete upstream MIT grant: {license_name}")


def validate_vendor_inventory(document: dict[str, object]) -> None:
    inventory = ROOT / str(document["vendorInventory"])
    records: dict[str, str] = {}
    try:
        inventory_lines = inventory.read_text(encoding="utf-8").splitlines()
    except OSError as error:
        fail(f"cannot read {inventory.relative_to(ROOT)}: {error}")
    for line in inventory_lines:
        match = re.fullmatch(r"([0-9a-f]{64})  (.+)", line)
        if match is None or match.group(2) in records:
            fail("vendor inventory has an invalid or duplicate line")
        records[match.group(2)] = match.group(1)
    if list(records) != sorted(records):
        fail("vendor inventory paths must be sorted")

    actual_paths = sorted(
        path.relative_to(ROOT).as_posix()
        for root in VENDOR_ROOTS
        for path in (ROOT / root).rglob("*")
        if path.is_file()
    )
    if actual_paths != list(records):
        fail("vendored parser files differ from the closed inventory")
    for relative_path in actual_paths:
        digest = hashlib.sha256((ROOT / relative_path).read_bytes()).hexdigest()
        if digest != records[relative_path]:
            fail(f"vendored parser digest mismatch: {relative_path}")


def main() -> None:
    document = load_json()
    validate_provenance(document)
    validate_vendor_inventory(document)
    print("parser provenance: closed inventory verified")


if __name__ == "__main__":
    main()
