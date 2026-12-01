import AppKit

@main
enum Main {
    @MainActor static func main() {
        let arguments = CommandLine.arguments
        if let index = arguments.firstIndex(of: "--render"), arguments.count > index + 2 {
            Render.run(scenario: arguments[index + 1], output: URL(filePath: arguments[index + 2]))
        } else if let index = arguments.firstIndex(of: "--probe"), arguments.count > index + 1, let pid = pid_t(arguments[index + 1]) {
            AccessibilityProbe.request(pid: pid)
        } else {
            let app = NSApplication.shared
            let delegate = AppDelegate()
            app.delegate = delegate
            app.setActivationPolicy(.regular)
            app.run()
        }
    }
}
