// swift-tools-version: 6.0
import PackageDescription

let vendor = Context.packageDirectory + "/vendor"
let whisper = vendor + "/whisper"
let sherpa = vendor + "/sherpa-onnx"

let package = Package(
    name: "Dictation",
    platforms: [.macOS("26.0")],
    targets: [
        .target(
            name: "CWhisper",
            cSettings: [.unsafeFlags(["-I\(whisper)/include"])],
            linkerSettings: [
                .unsafeFlags([
                    "-L\(whisper)/lib", "-lwhisper", "-lggml", "-lggml-base", "-lggml-cpu",
                    "-lggml-metal", "-lggml-blas",
                ]),
                .linkedLibrary("c++"),
                .linkedFramework("Accelerate"),
                .linkedFramework("Metal"),
                .linkedFramework("MetalKit"),
                .linkedFramework("Foundation"),
            ]
        ),
        .target(
            name: "CGigaAM",
            cSettings: [.unsafeFlags(["-I\(sherpa)/include"])],
            linkerSettings: [
                .unsafeFlags([
                    "-L\(sherpa)/lib", "-lsherpa-onnx-c-api", "-lsherpa-onnx-core",
                    "-lsherpa-onnx-fstfar", "-lsherpa-onnx-fst", "-lsherpa-onnx-kaldifst-core",
                    "-lkaldi-native-fbank-core", "-lkissfft-float", "-lkaldi-native-io-core",
                    "-lkaldi-decoder-core", "-lkaldi-hmm-gmm-core", "-lssentencepiece_core",
                    "-lutf8proc", "-lonnxruntime",
                ]),
                .linkedLibrary("c++"),
                .linkedFramework("Accelerate"),
            ]
        ),
        .executableTarget(
            name: "Dictation",
            dependencies: ["CWhisper", "CGigaAM"],
            swiftSettings: [.swiftLanguageMode(.v5)],
            linkerSettings: [
                .linkedFramework("Carbon"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("ServiceManagement"),
            ]
        ),
        .testTarget(name: "DictationTests", dependencies: ["Dictation"]),
    ]
)
