#!/bin/bash

# Create Xcode project using xcodebuild
cd ~/ClaudePromptRefiner

# Create Package.swift for Swift Package Manager
cat > Package.swift << 'PACKAGE'
// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "ClaudePromptRefiner",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "ClaudePromptRefiner", targets: ["ClaudePromptRefiner"])
    ],
    targets: [
        .executableTarget(
            name: "ClaudePromptRefiner",
            path: ".",
            sources: [
                "ClaudePromptRefinerApp.swift",
                "AppDelegate.swift",
                "ClipboardMonitor.swift",
                "SettingsView.swift"
            ]
        )
    ]
)
PACKAGE

echo "✅ Package.swift created"

# Generate Xcode project from Package.swift
swift package generate-xcodeproj 2>/dev/null || {
    echo "Note: generate-xcodeproj is deprecated, using 'open Package.swift' instead"
}

echo "✅ Project setup complete"
