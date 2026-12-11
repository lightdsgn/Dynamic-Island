// swift-tools-version:5.9
// Usado pelo VS Code (extensão Swift) para autocompletar e mostrar erros.
// Para compilar o app de verdade, use ./build.sh (ou a tarefa "Ilha: compilar e abrir").
import PackageDescription

let package = Package(
    name: "Ilha",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Ilha",
            path: "Ilha",
            exclude: ["Resources"]
        )
    ]
)
