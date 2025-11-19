//
//  ClaudeResponseExtractor.swift
//  ClaudePromptRefiner
//
//  Automatically extracts Claude's response from web or desktop app
//

import AppKit
import Foundation

class ClaudeResponseExtractor {
    var pollTimer: Timer?
    var onResponseExtracted: ((String) -> Void)?
    var attemptCount = 0
    let maxAttempts = 60 // Try for 60 seconds

    init(onResponseExtracted: @escaping (String) -> Void) {
        self.onResponseExtracted = onResponseExtracted
    }

    func startMonitoring() {
        print("🔍 Starting to monitor for Claude's response...")
        attemptCount = 0

        // Poll every 1 second to check if Claude finished responding
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.checkForResponse()
        }
    }

    func stopMonitoring() {
        pollTimer?.invalidate()
        pollTimer = nil
        print("⏹️  Stopped monitoring for response")
    }

    private func checkForResponse() {
        attemptCount += 1

        if attemptCount > maxAttempts {
            print("⏱️  Timeout: Claude didn't respond within 60 seconds")
            stopMonitoring()
            return
        }

        // Try to extract from Safari first
        if let response = extractFromSafari() {
            print("✅ Extracted response from Safari!")
            stopMonitoring()
            onResponseExtracted?(response)
            return
        }

        // Try Chrome
        if let response = extractFromChrome() {
            print("✅ Extracted response from Chrome!")
            stopMonitoring()
            onResponseExtracted?(response)
            return
        }

        // Try Claude Desktop
        if let response = extractFromClaudeDesktop() {
            print("✅ Extracted response from Claude Desktop!")
            stopMonitoring()
            onResponseExtracted?(response)
            return
        }

        if attemptCount % 5 == 0 {
            print("🔍 Still waiting... (attempt \(attemptCount)/\(maxAttempts))")
        }
    }

    private func extractFromSafari() -> String? {
        let script = """
        tell application "Safari"
            if (count of windows) is 0 then return ""

            set currentTab to current tab of window 1
            set currentURL to URL of currentTab

            -- Check if we're on Claude.ai
            if currentURL does not contain "claude.ai" then return ""

            -- Execute JavaScript to get the last assistant message
            set jsScript to "
                (function() {
                    // Find all message divs (Claude's responses)
                    const messages = document.querySelectorAll('[data-test-render-count]');
                    if (messages.length === 0) return '';

                    // Get the last message (most recent)
                    const lastMessage = messages[messages.length - 1];

                    // Check if Claude is still typing (loading indicator)
                    const isTyping = document.querySelector('[data-testid=stop-button]');
                    if (isTyping) return ''; // Still generating

                    // Get the text content
                    const textContent = lastMessage.innerText || lastMessage.textContent;
                    return textContent.trim();
                })();
            "

            set responseText to do JavaScript jsScript in currentTab

            return responseText
        end tell
        """

        return executeAppleScript(script)
    }

    private func extractFromChrome() -> String? {
        let script = """
        tell application "Google Chrome"
            if (count of windows) is 0 then return ""

            set currentTab to active tab of window 1
            set currentURL to URL of currentTab

            -- Check if we're on Claude.ai
            if currentURL does not contain "claude.ai" then return ""

            -- Execute JavaScript to get the last assistant message
            set jsScript to "
                (function() {
                    // Find all message divs
                    const messages = document.querySelectorAll('[data-test-render-count]');
                    if (messages.length === 0) return '';

                    // Get the last message
                    const lastMessage = messages[messages.length - 1];

                    // Check if still typing
                    const isTyping = document.querySelector('[data-testid=stop-button]');
                    if (isTyping) return '';

                    const textContent = lastMessage.innerText || lastMessage.textContent;
                    return textContent.trim();
                })();
            "

            set responseText to execute currentTab javascript jsScript

            return responseText
        end tell
        """

        return executeAppleScript(script)
    }

    private func extractFromClaudeDesktop() -> String? {
        // Try to use Accessibility API to read from Claude Desktop
        let script = """
        tell application "System Events"
            if not (exists process "Claude") then return ""

            tell process "Claude"
                -- Try to get the text from the main window
                try
                    set windowContent to value of static text of window 1
                    return windowContent as text
                on error
                    return ""
                end try
            end tell
        end tell
        """

        return executeAppleScript(script)
    }

    private func executeAppleScript(_ script: String) -> String? {
        var error: NSDictionary?
        let appleScript = NSAppleScript(source: script)
        let output = appleScript?.executeAndReturnError(&error)

        if error != nil {
            // Silently fail - this is expected when checking multiple browsers
            return nil
        }

        guard let stringValue = output?.stringValue, !stringValue.isEmpty else {
            return nil
        }

        // Filter out our own request
        if stringValue.contains("You are an expert prompt engineer") {
            return nil
        }

        // Must be substantial (more than 50 characters)
        if stringValue.count < 50 {
            return nil
        }

        return stringValue
    }

    deinit {
        stopMonitoring()
    }
}
