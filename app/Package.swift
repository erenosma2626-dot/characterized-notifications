// swift-tools-version: 6.0
import PackageDescription

var targets: [Target] = [
    .target(name: "COrt", exclude: ["LICENSE-onnxruntime"], linkerSettings: [.linkedLibrary("dl", .when(platforms: [.linux]))]),
    .systemLibrary(name: "CSQLite", providers: [.apt(["libsqlite3-dev"])]),
    .target(name: "CNCore"),
    .target(name: "CNSpeech", dependencies: ["CNCore", "COrt"]),
    .target(name: "CNLLM", dependencies: ["CNCore"]),
    .target(name: "CNWatcher", dependencies: ["CNCore", "CSQLite"]),
    .executableTarget(name: "cn-cli", dependencies: ["CNCore", "CNSpeech", "CNLLM", "CNWatcher"]),
    .testTarget(name: "CNCoreTests", dependencies: ["CNCore"]),
    .testTarget(name: "CNEngineTests", dependencies: ["CNCore", "CNSpeech", "CNLLM", "CNWatcher", "CSQLite"]),
]

#if os(macOS)
targets += [
    .target(name: "CNAudio", dependencies: ["CNCore", "CNSpeech"]),
    .executableTarget(name: "CNApp", dependencies: ["CNCore", "CNSpeech", "CNLLM", "CNWatcher", "CNAudio"]),
]
#endif

let package = Package(name: "CharacterizedNotifications", platforms: [.macOS(.v15)], targets: targets)
