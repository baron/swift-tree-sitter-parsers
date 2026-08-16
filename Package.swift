// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "SwiftTreeSitterParsers",
    products: [
        .library(name: "CTreeSitter", targets: ["CTreeSitter"]),
        .library(name: "CTreeSitterSwift", targets: ["CTreeSitterSwift"]),
        .library(
            name: "CTreeSitterJavaScriptTypeScript",
            targets: ["CTreeSitterJavaScriptTypeScript"]
        ),
        .library(name: "CTreeSitterPython", targets: ["CTreeSitterPython"]),
        .library(name: "CTreeSitterRust", targets: ["CTreeSitterRust"]),
        .library(name: "CTreeSitterGo", targets: ["CTreeSitterGo"]),
    ],
    targets: [
        .target(
            name: "CTreeSitter",
            path: "Sources/CTreeSitter",
            sources: ["src/lib.c"],
            publicHeadersPath: "include",
            cSettings: [
                .headerSearchPath("src"),
                .define("_POSIX_C_SOURCE", to: "200112L"),
                .define("_DEFAULT_SOURCE"),
                .define("_BSD_SOURCE"),
                .define("_DARWIN_C_SOURCE"),
            ]
        ),
        .target(
            name: "CTreeSitterSwift",
            path: "Sources/CTreeSitterSwift",
            publicHeadersPath: "include"
        ),
        .target(
            name: "CTreeSitterJavaScriptTypeScript",
            path: "Sources/CTreeSitterJavaScriptTypeScript",
            publicHeadersPath: "include",
            cSettings: [.headerSearchPath("src/typescript")]
        ),
        .target(
            name: "CTreeSitterPython",
            path: "Sources/CTreeSitterPython",
            publicHeadersPath: "include"
        ),
        .target(
            name: "CTreeSitterRust",
            path: "Sources/CTreeSitterRust",
            publicHeadersPath: "include"
        ),
        .target(
            name: "CTreeSitterGo",
            path: "Sources/CTreeSitterGo",
            publicHeadersPath: "include"
        ),
        .testTarget(
            name: "SwiftTreeSitterParsersTests",
            dependencies: [
                "CTreeSitter",
                "CTreeSitterSwift",
                "CTreeSitterJavaScriptTypeScript",
                "CTreeSitterPython",
                "CTreeSitterRust",
                "CTreeSitterGo",
            ]
        ),
    ],
    swiftLanguageModes: [.v6],
    cLanguageStandard: .c11
)
