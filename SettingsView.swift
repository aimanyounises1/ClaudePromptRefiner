//
//  SettingsView.swift
//  ClaudePromptRefiner
//

import SwiftUI

struct SettingsView: View {
    @AppStorage("promptTemplate") private var promptTemplate = """
    You are an expert prompt engineer. Refine and improve the following prompt to make it clearer, more specific, and more effective. Return ONLY the refined prompt without any explanations or meta-commentary.

    Original prompt:
    {PROMPT}
    """

    @AppStorage("autoDetectClaude") private var autoDetectClaude = true

    var body: some View {
        Form {
            Section(header: Text("Hotkey")) {
                HStack {
                    Text("Refine Prompt:")
                    Spacer()
                    Text("⌘⇧P")
                        .foregroundColor(.secondary)
                }
            }

            Section(header: Text("Prompt Template")) {
                TextEditor(text: $promptTemplate)
                    .frame(height: 200)
                    .font(.system(.body, design: .monospaced))
                    .border(Color.gray.opacity(0.2))

                Text("Use {PROMPT} as a placeholder for the selected text")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Section(header: Text("Behavior")) {
                Toggle("Auto-paste refined prompt", isOn: $autoDetectClaude)
                Text("Automatically paste Claude's response back to the original app")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("How to use:")
                        .font(.headline)
                    Text("1. Select text containing your prompt")
                    Text("2. Press ⌘⇧P")
                    Text("3. Claude will open with refinement request")
                    Text("4. Copy Claude's response")
                    Text("5. It will auto-paste back to your original app")
                }
                .font(.caption)
                .padding()
                .background(Color.blue.opacity(0.1))
                .cornerRadius(8)
            }
        }
        .padding()
        .frame(width: 500, height: 600)
    }
}

#Preview {
    SettingsView()
}
