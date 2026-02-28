// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "StudyPlanningKit",
    platforms: [
        .iOS(.v16),
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "StudyPlanningKit",
            targets: ["StudyPlanningKit"]
        )
    ],
    targets: [
        .target(
            name: "StudyPlanningKit"
        ),
        .testTarget(
            name: "StudyPlanningKitTests",
            dependencies: ["StudyPlanningKit"]
        )
    ]
)
