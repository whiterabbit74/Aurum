// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AurumApp",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "Aurum", targets: ["Aurum"])],
    dependencies: [
        .package(path: "/Users/mymac/Work/libs/swift_tradingview")
    ],
    targets: [
        .executableTarget(
            name: "Aurum",
            dependencies: [
                .product(name: "LightweightChartsNative", package: "swift_tradingview")
            ],
            path: "macOSApp/Sources/Aurum"
        )
    ]
)
