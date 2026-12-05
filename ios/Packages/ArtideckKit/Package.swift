// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "ArtideckKit",
  platforms: [.iOS("26.0"), .macOS("26.0")],
  products: [
    .library(name: "ArtideckKit", targets: ["ArtideckKit"]),
  ],
  targets: [
    .target(name: "ArtideckKit"),
    .testTarget(name: "ArtideckKitTests", dependencies: ["ArtideckKit"], resources: [.copy("Fixtures")]),
  ]
)
