import CTreeSitter
import CTreeSitterGo
import CTreeSitterJavaScriptTypeScript
import CTreeSitterPython
import CTreeSitterRust
import CTreeSitterSwift
import Foundation
import XCTest

final class ParserSmokeTests: XCTestCase {
    private struct Grammar {
        let id: String
        let source: String
        let language: () -> UnsafeRawPointer?
    }

    private let grammars: [Grammar] = [
        Grammar(
            id: "swift",
            source: "struct Greeting { let message: String }",
            language: { swift_tree_sitter_swift() }
        ),
        Grammar(
            id: "javascript",
            source: "export const answer = 42;",
            language: { swift_tree_sitter_javascript() }
        ),
        Grammar(
            id: "typescript",
            source: "const answer: number = 42;",
            language: { swift_tree_sitter_typescript() }
        ),
        Grammar(
            id: "python",
            source: "def answer() -> int:\n    return 42\n",
            language: { swift_tree_sitter_python() }
        ),
        Grammar(
            id: "rust",
            source: "fn answer() -> i32 { 42 }",
            language: { swift_tree_sitter_rust() }
        ),
        Grammar(
            id: "go",
            source: "package main\nfunc answer() int { return 42 }\n",
            language: { swift_tree_sitter_go() }
        ),
    ]

    func testEveryGrammarLinksHasCompatibleABIAndParses() throws {
        XCTAssertEqual(grammars.map(\.id), [
            "swift",
            "javascript",
            "typescript",
            "python",
            "rust",
            "go",
        ])

        for grammar in grammars {
            let rawLanguage = try XCTUnwrap(
                grammar.language(),
                "\(grammar.id) entry point returned null"
            )
            let language = OpaquePointer(rawLanguage)
            let abiVersion = ts_language_abi_version(language)
            XCTAssertGreaterThanOrEqual(
                abiVersion,
                UInt32(TREE_SITTER_MIN_COMPATIBLE_LANGUAGE_VERSION),
                "\(grammar.id) grammar ABI is older than the vendored core supports"
            )
            XCTAssertLessThanOrEqual(
                abiVersion,
                UInt32(TREE_SITTER_LANGUAGE_VERSION),
                "\(grammar.id) grammar ABI is newer than the vendored core supports"
            )

            let parser = try XCTUnwrap(ts_parser_new())
            defer { ts_parser_delete(parser) }
            XCTAssertTrue(
                ts_parser_set_language(parser, language),
                "\(grammar.id) grammar was rejected by the vendored core"
            )

            let tree = grammar.source.withCString { sourcePointer in
                ts_parser_parse_string(
                    parser,
                    nil,
                    sourcePointer,
                    UInt32(grammar.source.utf8.count)
                )
            }
            let parsedTree = try XCTUnwrap(tree, "\(grammar.id) parser returned no tree")
            defer { ts_tree_delete(parsedTree) }
            let root = ts_tree_root_node(parsedTree)
            XCTAssertFalse(ts_node_is_null(root), "\(grammar.id) root node is null")
            let rootType = try XCTUnwrap(ts_node_type(root))
            XCTAssertFalse(String(cString: rootType).isEmpty)
        }
    }

    func testDeclaredAndOnDiskInventoriesAreClosed() throws {
        let packageRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let versionsURL = packageRoot.appendingPathComponent("Config/ParserVersions.json")
        let document = try XCTUnwrap(
            try JSONSerialization.jsonObject(with: Data(contentsOf: versionsURL))
                as? [String: Any]
        )

        XCTAssertEqual(document["schemaVersion"] as? Int, 3)
        XCTAssertEqual(
            document["vendorInventory"] as? String,
            "Config/ParserVendorInventory.sha256"
        )
        let core = try XCTUnwrap(document["core"] as? [String: Any])
        XCTAssertEqual(core["target"] as? String, "CTreeSitter")

        let grammarDocuments = try XCTUnwrap(document["grammars"] as? [[String: Any]])
        let declared = Dictionary(
            uniqueKeysWithValues: try grammarDocuments.map { grammar in
                (
                    try XCTUnwrap(grammar["id"] as? String),
                    (
                        try XCTUnwrap(grammar["target"] as? String),
                        try XCTUnwrap(grammar["languageIDs"] as? [String])
                    )
                )
            }
        )
        XCTAssertEqual(Set(declared.keys), [
            "swift",
            "javascript-typescript",
            "python",
            "rust",
            "go",
        ])
        XCTAssertEqual(declared["swift"]?.0, "CTreeSitterSwift")
        XCTAssertEqual(declared["swift"]?.1, ["swift"])
        XCTAssertEqual(
            declared["javascript-typescript"]?.0,
            "CTreeSitterJavaScriptTypeScript"
        )
        XCTAssertEqual(
            declared["javascript-typescript"]?.1,
            ["javascript", "typescript"]
        )
        XCTAssertEqual(declared["python"]?.0, "CTreeSitterPython")
        XCTAssertEqual(declared["rust"]?.0, "CTreeSitterRust")
        XCTAssertEqual(declared["go"]?.0, "CTreeSitterGo")

        let inventoryURL = packageRoot.appendingPathComponent(
            "Config/ParserVendorInventory.sha256"
        )
        let inventoryLines = try String(contentsOf: inventoryURL, encoding: .utf8)
            .split(separator: "\n")
            .map(String.init)
        XCTAssertEqual(inventoryLines.count, 88)

        var recordedPaths: [String] = []
        for line in inventoryLines {
            XCTAssertGreaterThanOrEqual(line.count, 67)
            let digest = String(line.prefix(64))
            XCTAssertNotNil(
                digest.range(of: "^[0-9a-f]{64}$", options: .regularExpression)
            )
            let separatorStart = line.index(line.startIndex, offsetBy: 64)
            let separatorEnd = line.index(separatorStart, offsetBy: 2)
            XCTAssertEqual(String(line[separatorStart..<separatorEnd]), "  ")
            recordedPaths.append(String(line[separatorEnd...]))
        }
        XCTAssertEqual(recordedPaths, recordedPaths.sorted())

        let sourceRoots = [
            "Sources/CTreeSitter",
            "Sources/CTreeSitterSwift",
            "Sources/CTreeSitterJavaScriptTypeScript",
            "Sources/CTreeSitterPython",
            "Sources/CTreeSitterRust",
            "Sources/CTreeSitterGo",
        ]
        let actualPaths = try sourceRoots.flatMap { relativeRoot -> [String] in
            let rootURL = packageRoot.appendingPathComponent(relativeRoot)
            let enumerator = try XCTUnwrap(
                FileManager.default.enumerator(
                    at: rootURL,
                    includingPropertiesForKeys: [.isRegularFileKey]
                )
            )
            return try enumerator.compactMap { item in
                let fileURL = try XCTUnwrap(item as? URL)
                let values = try fileURL.resourceValues(forKeys: [.isRegularFileKey])
                guard values.isRegularFile == true else { return nil }
                return String(fileURL.path.dropFirst(packageRoot.path.count + 1))
            }
        }.sorted()
        XCTAssertEqual(actualPaths, recordedPaths)
    }
}
