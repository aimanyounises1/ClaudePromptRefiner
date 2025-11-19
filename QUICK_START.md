# ⚡ Quick Start - Claude Prompt Refiner

## What You Have

A complete macOS menu bar app that refines prompts using your Claude subscription (no API key needed).

**Files created:**
- ✅ ClaudePromptRefinerApp.swift - Main app entry
- ✅ AppDelegate.swift - Core logic (hotkey, clipboard, automation)
- ✅ ClipboardMonitor.swift - Watches for Claude's responses
- ✅ SettingsView.swift - Settings UI
- ✅ Info.plist - Permissions configuration
- ✅ README.md - Full documentation
- ✅ BUILD_INSTRUCTIONS.md - Detailed build steps

## 🚀 3-Minute Setup

### 1. Create Xcode Project
```bash
open -a Xcode
```

Then:
- **File → New → Project**
- Choose **macOS → App**
- Product Name: `ClaudePromptRefiner`
- Interface: **SwiftUI**
- Language: **Swift**
- Save Location: `/Users/aimanyounis/ClaudePromptRefiner`

### 2. Add Files to Project

The files are already in the folder! Just drag them into Xcode:
1. Delete the default `ContentView.swift`
2. Drag all `.swift` files from Finder into Xcode project navigator
3. Replace `Info.plist` contents

### 3. Build & Run
- Press **⌘R** to build and run
- Grant **Accessibility** permissions when prompted
- Look for 🪄 icon in menu bar

### 4. Test It
1. Open any text editor
2. Type: `write a story`
3. Select the text
4. Press **⌘⇧P**
5. Claude opens → Copy response → Auto-pastes back!

## 🎯 How It Works

```
You select text: "write a story"
        ↓
Press ⌘⇧P
        ↓
App captures text & opens Claude
        ↓
Auto-pastes: "You are an expert prompt engineer. Refine: write a story"
        ↓
You copy Claude's refined response
        ↓
App detects clipboard change
        ↓
Auto-pastes back to your original app!
```

## 🔑 Key Features

1. **No API Key Required** - Uses your Claude subscription
2. **Global Hotkey** - Works in any app (⌘⇧P)
3. **Auto-Paste** - Monitors clipboard and pastes back automatically
4. **Flexible** - Works with Claude Desktop OR Claude web
5. **Customizable** - Change the prompt template in settings

## 🛠️ Permissions Needed

After first launch, enable in **System Settings**:
- ✅ **Privacy & Security → Accessibility** → Enable ClaudePromptRefiner
- ✅ **Privacy & Security → Automation** (if prompted)

## 📖 Example Use Case

### Before:
```
"write code for sorting"
```

### After ⌘⇧P + Claude:
```
Write a Python function to sort a list of integers using the quicksort algorithm. Include:
- Clear function signature with type hints
- Docstring explaining parameters and return value
- In-place sorting implementation
- Time complexity analysis in comments
- Example usage with test cases
```

## 🎨 Customization

Open Settings (click menu bar icon → Settings) to:
- ✅ Change the prompt template
- ✅ Modify the refinement instructions
- ✅ Toggle auto-paste behavior

## 🐛 Troubleshooting

| Problem | Solution |
|---------|----------|
| Hotkey doesn't work | Grant Accessibility permissions |
| Can't capture text | Must select text before pressing hotkey |
| Auto-paste not working | Make sure to copy (⌘C) Claude's response |
| Claude doesn't open | Install Claude Desktop or use browser fallback |

## 🚀 Next Steps

1. **Build the app** (follow BUILD_INSTRUCTIONS.md)
2. **Test it** with a simple prompt
3. **Customize** the prompt template in settings
4. **Share** with your team! (Archive → Export)

## 💡 Pro Tips

1. **Use in any app** - Works in VS Code, TextEdit, Slack, etc.
2. **Chain refinements** - Select refined prompt and refine again
3. **Custom templates** - Create domain-specific refinement prompts
4. **Quick workflow** - Select → ⌘⇧P → Copy → Done!

## 📚 More Info

- See `README.md` for full documentation
- See `BUILD_INSTRUCTIONS.md` for detailed build steps
- Check `AppDelegate.swift` to customize hotkey

---

**Ready to build?** Follow BUILD_INSTRUCTIONS.md or open Xcode now! 🎉
