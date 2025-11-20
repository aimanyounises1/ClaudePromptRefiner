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
    var onTimeout: (() -> Void)?
    var attemptCount = 0
    let maxAttempts = 90 // Increased to 90 seconds

    init(onResponseExtracted: @escaping (String) -> Void, onTimeout: (() -> Void)? = nil) {
        self.onResponseExtracted = onResponseExtracted
        self.onTimeout = onTimeout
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
            print("⏱️  Timeout: Claude didn't respond within 90 seconds")
            stopMonitoring()
            onTimeout?()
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

    private func getExtractionJavaScript() -> String {
        return """
            (function() {
                const debug = {};
                
                // Helper to get text from an element
                function getText(el) {
                    if (!el) return '';
                    return (el.innerText || el.textContent || '').trim();
                }

                // Check if Claude is still generating (stop button exists)
                const stopSelectors = [
                    '[data-testid="stop-button"]',
                    'button[aria-label="Stop generating"]',
                    '.stop-button' 
                ];
                
                let foundStop = false;
                for (let sel of stopSelectors) {
                    if (document.querySelector(sel)) {
                        foundStop = true;
                        debug.stopButtonFound = sel;
                        break;
                    }
                }
                
                if (foundStop) {
                    return JSON.stringify({
                        status: 'generating',
                        debug: debug
                    });
                }

                // Selectors for messages
                let lastMessage = null;
                
                // Strategy 1: Look for specific assistant message containers
                const assistantMessages = document.querySelectorAll('.font-claude-message');
                debug.assistantMessageCount = assistantMessages.length;
                
                if (assistantMessages.length > 0) {
                    lastMessage = assistantMessages[assistantMessages.length - 1];
                }

                // Strategy 2: Fallback to data-test-render-count
                if (!lastMessage) {
                    const renderCounts = document.querySelectorAll('[data-test-render-count]');
                    debug.renderCountCount = renderCounts.length;
                    
                    if (renderCounts.length > 0) {
                        lastMessage = renderCounts[renderCounts.length - 1];
                    }
                }

                if (!lastMessage) {
                    return JSON.stringify({
                        status: 'no_message_found',
                        debug: debug
                    });
                }

                let text = getText(lastMessage);
                debug.rawTextPreview = text.substring(0, 50);
                
                // CRITICAL: Filter out known spam/footer text
                if (text.includes('במידה ונמחק') || text.includes('יוזר גיבוי')) {
                    return JSON.stringify({
                        status: 'spam_detected',
                        debug: debug
                    });
                }
                
                // Filter out "Copy" or "Retry" if they were captured
                text = text.replace(/Copy\\s*$/, '').replace(/Retry\\s*$/, '');
                
                return JSON.stringify({
                    status: 'success',
                    text: text,
                    debug: debug
                });
            })();
        """
    }

    private func extractFromSafari() -> String? {
        let jsScript = getExtractionJavaScript()
        // Escape for AppleScript: first backslashes, then quotes
        let escapedJsScript = jsScript
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        
        let script = """
        tell application "Safari"
            if (count of windows) is 0 then return ""

            set currentTab to current tab of window 1
            set currentURL to URL of currentTab

            -- Check if we're on Claude.ai
            if currentURL does not contain "claude.ai" then return ""

            set jsScript to "\(escapedJsScript)"

            set responseText to do JavaScript jsScript in currentTab

            return responseText
        end tell
        """

        return executeAppleScript(script)
    }

    private func extractFromChrome() -> String? {
        let jsScript = getExtractionJavaScript()
        // Escape for AppleScript: first backslashes, then quotes
        let escapedJsScript = jsScript
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        
        let script = """
        tell application "Google Chrome"
            if (count of windows) is 0 then return ""

            set currentTab to active tab of window 1
            set currentURL to URL of currentTab

            -- Check if we're on Claude.ai
            if currentURL does not contain "claude.ai" then return ""

            set jsScript to "\(escapedJsScript)"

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

        // For Desktop, we can't use the JSON approach easily, so we keep the old logic but wrap it
        // This might need future improvement if Desktop is the issue
        if let result = executeAppleScript(script, isJSON: false) {
             return result
        }
        return nil
    }

    private func executeAppleScript(_ script: String, isJSON: Bool = true) -> String? {
        var error: NSDictionary?
        let appleScript = NSAppleScript(source: script)
        let output = appleScript?.executeAndReturnError(&error)

        if error != nil {
            return nil
        }

        guard let stringValue = output?.stringValue, !stringValue.isEmpty else {
            return nil
        }
        
        if !isJSON {
            // Legacy/Desktop path
            if stringValue.contains("You are an expert prompt engineer") { return nil }
            if stringValue == "Copy" || stringValue == "Retry" { return nil }
            if stringValue.count < 10 { return nil }
            return stringValue
        }

        // Parse JSON response
        guard let data = stringValue.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any],
              let status = json["status"] as? String else {
            print("⚠️ Failed to parse JS response: \(stringValue.prefix(100))")
            return nil
        }
        
        // Log debug info occasionally
        if attemptCount % 10 == 0 {
            if let debug = json["debug"] as? [String: Any] {
                print("🐛 Debug Info (Attempt \(attemptCount)): \(debug)")
            }
        }
        
        if status == "success", let text = json["text"] as? String {
            // Final sanity checks
            if text.contains("You are an expert prompt engineer") { return nil }
            if text.count < 10 { return nil }
            return text
        } else if status == "generating" {
            // Still generating
            return nil
        } else if status == "spam_detected" {
            print("⚠️ Spam detected and ignored")
            return nil
        } else {
            // No message found or other error
            return nil
        }
    }

    deinit {
        stopMonitoring()
    }
}
