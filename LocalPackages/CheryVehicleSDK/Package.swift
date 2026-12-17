// swift-tools-version: 5.9
import PackageDescription

let package = Package(
  name: "CheryVehicleSDK",
  platforms: [.iOS(.v15), .macOS(.v12), .watchOS(.v8)],
  products: [
    .library(name: "CheryVehicleSDK", targets: ["CheryVehicleSDK"]),
  ],
  targets: [
    .target(
      name: "CheryVehicleSDK",
      path: "apple/Sources/CheryVehicleSDK",
      resources: [
        .copy("protocol_defaults.json"),
        .copy("stsp_defaults.json"),
        .copy("control_catalog.json"),
      ]),
  ])
