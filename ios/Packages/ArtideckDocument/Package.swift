// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "ArtideckDocument",
  defaultLocalization: "en",
  platforms: [.iOS("26.0")],
  products: [
    .library(name: "ArtideckDocument", targets: ["ArtideckDocument"]),
    .library(name: "LoroBinding", targets: ["LoroBinding"]),
  ],
  dependencies: [
    .package(path: "../lexical-swift"),
    .package(path: "../ArtideckKit"),
    .package(url: "https://github.com/loro-dev/loro-swift.git", exact: "1.8.1"),
    .package(url: "https://github.com/mgriebling/SwiftMath.git", exact: "1.8.0"),
  ],
  targets: [
    .target(
      name: "ArtideckDocument",
      dependencies: [
        .product(name: "Lexical", package: "lexical-swift"),
        .product(name: "LexicalListPlugin", package: "lexical-swift"),
        .product(name: "LexicalLinkPlugin", package: "lexical-swift"),
        .product(name: "HaklexNodes", package: "lexical-swift"),
        .product(name: "ArtideckKit", package: "ArtideckKit"),
        .product(name: "SwiftMath", package: "SwiftMath"),
        "LoroBinding",
      ],
      resources: [.process("Resources"), .copy("Catalog")]
    ),
    .target(
      name: "LoroBinding",
      dependencies: [
        .product(name: "Lexical", package: "lexical-swift"),
        .product(name: "Loro", package: "loro-swift"),
        .product(name: "ArtideckKit", package: "ArtideckKit"),
      ]
    ),
    .testTarget(
      name: "ArtideckDocumentTests",
      dependencies: ["ArtideckDocument", "LoroBinding"],
      resources: [.copy("Fixtures")]
    ),
  ]
)
