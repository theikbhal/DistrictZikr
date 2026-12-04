// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "DistrictZikr",
    platforms: [.macOS(.v13)],
    targets: [.executableTarget(name: "DistrictZikr", path: "Sources/DistrictZikr")]
)
