# 🧪 Final Test Guide - Claude Prompt Refiner

## ✅ What We Built

A macOS menu bar app that:
1. **Captures** your draft prompt when you press ⌘⇧P
2. **Sends** it to Claude for refinement
3. **Automatically extracts** Claude's refined response
4. **Copies to clipboard** (no manual copying needed!)

---

## 🚀 Testing Steps

### **Step 1: Ensure App is Running**
Look for the **wand icon** 🪄 in your menu bar (top right).
- If not there: Open Xcode → Press ⌘R to run

### **Step 2: Grant Accessibility Permissions** ⚠️ CRITICAL
1. Open **System Settings** → **Privacy & Security** → **Accessibility**
2. Click the **lock** 🔒 (bottom left) and enter password
3. Click **"+"** button
4. Navigate to:
   ```
   /Users/aimanyounis/Library/Developer/Xcode/DerivedData/
   ClaudePromptRefiner-*/Build/Products/Debug/ClaudePromptRefiner.app
   ```
5. Select it and **enable the checkbox** ✅
6. **Restart the app** in Xcode (⌘. then ⌘R)

### **Step 3: Create Test Prompt**
1. Open **TextEdit** (or any text editor)
2. Type this:
   ```
   write code to sort numbers
   ```
3. **Select all the text** (⌘A or triple-click)

### **Step 4: Trigger the Refinement**
4. Press **⌘⇧P** (Command+Shift+P)

### **Step 5: What Should Happen**
```
⏳ In Xcode Console:
   - "🔥 Hotkey triggered!"
   - "📝 Selected text: write code to sort numbers..."
   - "🌐 Opening Claude.ai in browser..."
   - "⏳ Waiting for Claude's response..."
   - "🔍 Starting to monitor for Claude's response..."
   - "🔍 Still waiting... (attempt X/60)"
   
After ~15-30 seconds:
   - "✅ Extracted response from Safari!" (or Chrome)
   - "📋 Refined prompt copied to clipboard!"
   
💻 On Screen:
   - Claude.ai opens in your browser
   - Refinement request gets pasted automatically
   - Claude generates refined prompt
   - Notification: "✅ Refined Prompt Ready - Copied to clipboard!"
```

### **Step 6: Paste Refined Prompt**
6. Go back to TextEdit (or anywhere)
7. Press **⌘V** to paste
8. **You should see a much better, detailed prompt!** 🎉

---

## 🐛 Troubleshooting

### "No Text Selected" notification?
❌ **Accessibility permissions not granted**
→ Follow Step 2 above carefully

### Claude opens but nothing happens?
⏳ **Wait longer** - it takes 15-30 seconds
→ Check Xcode console for "🔍 Still waiting..." messages

### "Timeout: Claude didn't respond within 60 seconds"?
🌐 **Claude took too long or page didn't load**
→ Try again, ensure good internet connection

### Nothing copied to clipboard?
📋 **JavaScript extraction might have failed**
→ Check Xcode console for error messages
→ Try using Safari instead of Chrome (better automation support)

---

## 📊 Expected vs Current Behavior

| Step | What Happens | Status |
|------|--------------|---------|
| Select text | App detects selection | ✅ (if Accessibility granted) |
| Press ⌘⇧P | Hotkey triggers | ✅ |
| Open Claude | Browser opens to claude.ai/new | ✅ |
| Paste request | Auto-pastes refinement request | ✅ |
| Wait for Claude | App polls every 1 second | ✅ |
| Extract response | JavaScript reads Claude's text | ✅ |
| Copy to clipboard | Refined prompt in clipboard | ✅ |
| Notification | Shows "Ready" message | ✅ |

---

## 🎯 Example Test

**Input (what you type):**
```
write a function to calculate fibonacci
```

**Expected Output (in clipboard after ~20 seconds):**
```
Write a recursive Python function to calculate the nth Fibonacci number with:
- Function signature: fibonacci(n: int) -> int
- Input validation for negative numbers
- Memoization using @lru_cache decorator for performance
- Docstring explaining parameters and return value
- Time complexity: O(n) with memoization
- Example usage showing fibonacci(10)
- Unit tests covering edge cases (n=0, n=1, n=10)
```

---

## 🔍 Console Messages to Look For

✅ **Success indicators:**
```
✅ Claude Prompt Refiner started
✅ Hotkey registered: ⌘⇧P
🔥 Hotkey triggered!
📝 Selected text: ...
🌐 Opening Claude.ai in browser...
🔍 Starting to monitor for Claude's response...
✅ Extracted response from Safari!
📋 Refined prompt copied to clipboard!
```

❌ **Error indicators:**
```
❌ No text selected
⏱️ Timeout: Claude didn't respond within 60 seconds
Unable to obtain a task name port right for pid...
```

---

## 🎉 Success Criteria

You'll know it worked when:
1. ✅ No "No Text Selected" error
2. ✅ Claude.ai opens automatically
3. ✅ Request is pasted into Claude
4. ✅ Notification appears: "✅ Refined Prompt Ready"
5. ✅ When you paste (⌘V), you see a much better prompt!

---

**Ready to test? Follow steps 1-6 above!** 🚀
