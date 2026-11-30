---
description: Build the Ledge macOS app, run unit tests, and fix any compiler or test errors.
---

1. Check which build system is present at the workspace root (`Ledge.xcodeproj` or `Package.swift`).
2. Run the debug build and test suite:
   - If `Ledge.xcodeproj` exists:
     `xcodebuild -project Ledge.xcodeproj -scheme Ledge -configuration Debug build test`
   - If `Package.swift` exists:
     `swift build && swift test`
3. If any compiler error, warning, or test failure occurs, inspect the failing file, fix the root cause cleanly, and re-run the build/test command until it exits with code 0.
4. Summarize what was verified in 3 concise bullet points.
