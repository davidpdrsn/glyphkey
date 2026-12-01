import GlyphkeyCore
import SwiftUI

@MainActor @Observable final class AppModel {
    enum Permission { case granted, missing }

    var permission: Permission
    var trigger: Trigger
    var isRecording = false

    @ObservationIgnored var startRecording: () -> Void = {}
    @ObservationIgnored var stopRecording: () -> Void = {}

    init(permission: Permission, trigger: Trigger) {
        self.permission = permission
        self.trigger = trigger
    }
}

struct SettingsView: View {
    let model: AppModel

    var body: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    Image(nsImage: NSApp.applicationIconImage ?? NSImage())
                        .resizable()
                        .frame(width: 48, height: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Glyphkey").font(.headline)
                        Text("In any text field, press \(model.trigger.combo.text), then press the shortcut to write, such as ⇧⌘S. Press \(model.trigger.combo.text) again to cancel.")
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, 4)
            }

            Section {
                LabeledContent("Accessibility") {
                    switch model.permission {
                    case .granted:
                        Label("Allowed", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    case .missing:
                        Button("Open System Settings") {
                            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                        }
                    }
                }
                LabeledContent("Shortcut") {
                    HStack {
                        if model.isRecording {
                            Text("Press a shortcut…").foregroundStyle(.secondary)
                            Button("Cancel") { model.stopRecording() }
                        } else {
                            Text(model.trigger.combo.text)
                                .font(.system(.body, design: .rounded).weight(.medium))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(.quaternary, in: RoundedRectangle(cornerRadius: 5))
                            Button("Change") { model.startRecording() }
                                .disabled(model.permission == .missing)
                        }
                    }
                }
            } footer: {
                if model.permission == .missing {
                    Text("Glyphkey needs Accessibility access to see key presses and type into other apps. Turn on Glyphkey in Privacy & Security > Accessibility.")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 440)
        .fixedSize()
    }
}
