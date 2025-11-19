//
//  ClaudePromptRefinerApp.swift
//  ClaudePromptRefiner
//
//  A menu bar app that refines prompts using Claude
//

import SwiftUI

@main
struct ClaudePromptRefinerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            SettingsView()
        }
    }
}
