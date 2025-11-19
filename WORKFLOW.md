# Claude Prompt Refiner - Workflow Diagram

## Complete Workflow

```
┌─────────────────────────────────────────────────────────────────────┐
│                     CLAUDE PROMPT REFINER                           │
│                    Menu Bar App Workflow                            │
└─────────────────────────────────────────────────────────────────────┘

Step 1: USER WRITES DRAFT PROMPT
┌────────────────────────────────┐
│  TextEdit / VS Code / Any App  │
│                                │
│  "write a story about cats"    │
│   ^^^^^^^^^^^^^^^^^^^^^^^^     │ ← User selects this text
└────────────────────────────────┘
                ↓
                ↓ User presses ⌘⇧P
                ↓

Step 2: APP CAPTURES SELECTED TEXT
┌────────────────────────────────┐
│   ClaudePromptRefiner App      │
│                                │
│  1. Simulates ⌘C               │
│  2. Reads clipboard            │
│  3. Captures: "write a story   │
│     about cats"                │
└────────────────────────────────┘
                ↓
                ↓ Formats prompt
                ↓

Step 3: APP CREATES REFINEMENT REQUEST
┌─────────────────────────────────────────────────────────────┐
│  Clipboard now contains:                                     │
│                                                              │
│  "You are an expert prompt engineer. Refine and improve     │
│   the following prompt to make it clearer, more specific,   │
│   and more effective. Return ONLY the refined prompt        │
│   without explanations.                                     │
│                                                              │
│   Original prompt:                                          │
│   write a story about cats"                                 │
└─────────────────────────────────────────────────────────────┘
                ↓
                ↓ Opens Claude
                ↓

Step 4: APP OPENS CLAUDE & AUTO-PASTES
┌────────────────────────────────┐    ┌────────────────────────────────┐
│  Try Claude Desktop first:     │ OR │  Fallback to Claude web:       │
│                                │    │                                │
│  1. Open Claude.app            │    │  1. Open claude.ai/new         │
│  2. Wait 1 second              │    │  2. Wait 2 seconds             │
│  3. Simulate ⌘V (paste)        │    │  3. Simulate ⌘V (paste)        │
└────────────────────────────────┘    └────────────────────────────────┘
                ↓
                ↓ Request appears in Claude
                ↓

Step 5: CLAUDE PROCESSES REQUEST
┌─────────────────────────────────────────────────────────────┐
│  Claude Desktop / Claude.ai                                  │
│                                                              │
│  [Your refined prompt appears here]                         │
│                                                              │
│  "Write a compelling short story (800-1000 words) about a  │
│   cat protagonist with:                                     │
│   - A clear three-act structure                            │
│   - Distinct personality traits and motivations            │
│   - A central conflict (internal or external)              │
│   - Rich sensory descriptions                              │
│   - An emotionally resonant resolution                     │
│                                                              │
│   Setting: Contemporary urban environment                   │
│   Tone: Warm and introspective"                            │
└─────────────────────────────────────────────────────────────┘
                ↓
                ↓ User copies response (⌘C)
                ↓

Step 6: APP DETECTS CLIPBOARD CHANGE
┌────────────────────────────────┐
│   ClipboardMonitor (running)   │
│                                │
│  • Checks clipboard every 0.5s │
│  • Detects new content         │
│  • Validates it's not our      │
│    original request            │
│  • Triggers auto-paste         │
└────────────────────────────────┘
                ↓
                ↓ Switches back to original app
                ↓

Step 7: APP AUTO-PASTES REFINED PROMPT
┌────────────────────────────────┐
│  TextEdit / VS Code / Any App  │
│                                │
│  write a story about cats      │ ← Original (selected)
│                                │
│  ↓ Replaced with:              │
│                                │
│  Write a compelling short      │
│  story (800-1000 words)...     │ ← Refined prompt!
└────────────────────────────────┘
                ↓
                ↓ ✅ DONE!
                ↓

Step 8: USER CONTINUES WORKING
┌────────────────────────────────┐
│  You now have a refined,       │
│  professional prompt ready to  │
│  use with any LLM or tool!     │
│                                │
│  Can refine again by selecting │
│  and pressing ⌘⇧P              │
└────────────────────────────────┘
```

## Technical Architecture

```
┌──────────────────────────────────────────────────────────────┐
│                     APPLICATION LAYERS                        │
└──────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────┐
│  PRESENTATION LAYER                                          │
│  • Menu Bar Icon (NSStatusItem)                             │
│  • Settings Window (SwiftUI)                                │
│  • Notifications (NSUserNotification)                       │
└─────────────────────────────────────────────────────────────┘
                            ↕
┌─────────────────────────────────────────────────────────────┐
│  BUSINESS LOGIC LAYER                                        │
│  • AppDelegate (Coordinator)                                │
│    - Hotkey registration (Carbon EventHotKey API)           │
│    - Text capture logic                                     │
│    - Claude integration orchestration                       │
│    - State management                                       │
└─────────────────────────────────────────────────────────────┘
                            ↕
┌─────────────────────────────────────────────────────────────┐
│  SERVICE LAYER                                               │
│  • ClipboardMonitor                                         │
│    - Timer-based polling (0.5s interval)                    │
│    - Change detection                                       │
│    - Content validation                                     │
└─────────────────────────────────────────────────────────────┘
                            ↕
┌─────────────────────────────────────────────────────────────┐
│  SYSTEM INTEGRATION LAYER                                    │
│  • Accessibility API (CGEvent for keyboard simulation)      │
│  • Pasteboard (NSPasteboard)                               │
│  • NSWorkspace (app launching)                             │
│  • AppleScript/URL schemes (Claude Desktop)                │
└─────────────────────────────────────────────────────────────┘
```

## State Machine

```
        ┌──────────┐
        │  IDLE    │ ← Initial state
        └────┬─────┘
             │
             │ ⌘⇧P pressed
             ↓
    ┌─────────────────┐
    │ CAPTURING_TEXT  │
    └────┬────────────┘
         │
         │ Text captured
         ↓
    ┌──────────────────┐
    │ OPENING_CLAUDE   │
    └────┬─────────────┘
         │
         │ Claude opened & pasted
         ↓
    ┌──────────────────────┐
    │ WAITING_FOR_RESPONSE │ ← Clipboard monitor active
    └────┬─────────────────┘
         │
         │ User copies response
         ↓
    ┌──────────────────┐
    │ AUTO_PASTING     │
    └────┬─────────────┘
         │
         │ Paste complete
         ↓
        ┌──────────┐
        │  IDLE    │ ← Back to ready
        └──────────┘
```

## Key Technologies Used

1. **Carbon EventHotKey API** - Global hotkey registration
2. **CGEvent** - Keyboard event simulation (⌘C, ⌘V)
3. **NSPasteboard** - Clipboard access and manipulation
4. **NSWorkspace** - Application launching and activation
5. **Timer** - Clipboard polling (ClipboardMonitor)
6. **SwiftUI** - Settings interface
7. **AppKit** - Menu bar integration

## Security & Privacy

```
┌─────────────────────────────────────────────────────────────┐
│  PERMISSIONS REQUIRED                                        │
├─────────────────────────────────────────────────────────────┤
│  ✅ Accessibility Access                                     │
│     → Required to simulate keyboard events (⌘C, ⌘V)         │
│     → System Settings → Privacy → Accessibility             │
│                                                              │
│  ✅ Automation (optional)                                    │
│     → May be requested for controlling other apps           │
│     → System Settings → Privacy → Automation                │
└─────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────┐
│  DATA HANDLING                                               │
├─────────────────────────────────────────────────────────────┤
│  • No persistent storage of prompts                         │
│  • No logging or analytics                                  │
│  • No network requests (except opening Claude)              │
│  • Text only in memory during active session                │
│  • Clipboard monitoring only when waiting for response      │
└─────────────────────────────────────────────────────────────┘
```

## Performance Characteristics

- **Hotkey Latency:** ~50ms (Carbon API)
- **Text Capture:** ~100ms (clipboard operation)
- **Claude Launch:** 1-2 seconds (app launch time)
- **Clipboard Poll Rate:** 0.5 seconds (configurable)
- **Auto-Paste Delay:** 300-500ms (ensures app focus)
- **Memory Usage:** <20MB (lightweight menu bar app)

---

This workflow leverages your existing Claude subscription without any API costs! 🎉
