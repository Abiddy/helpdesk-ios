// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "HelpDeskFonts",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "HelpDeskFonts", targets: ["HelpDeskFonts"]),
    ],
    targets: [
        .target(
            name: "HelpDeskFonts",
            resources: [.process("Resources")]
        ),
    ]
)
