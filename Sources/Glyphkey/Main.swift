import AppKit

@main
enum Main {
    @MainActor static func main() {
        let arguments = CommandLine.arguments
        if let index = arguments.firstIndex(of: "--render"), arguments.count > index + 2 {
            Render.run(scenario: arguments[index + 1], output: URL(filePath: arguments[index + 2]))
        } else if let index = arguments.firstIndex(of: "--render-icon"), arguments.count > index + 2, let size = Int(arguments[index + 1]) {
            AppIcon.write(size: size, to: URL(filePath: arguments[index + 2]))
        } else {
            let app = NSApplication.shared
            let delegate = AppDelegate()
            app.delegate = delegate
            app.setActivationPolicy(.regular)
            app.run()
        }
    }
}
