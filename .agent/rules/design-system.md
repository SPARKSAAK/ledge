# Ledge Design System (Anti-Vibe-Coding Spec)

Every UI component in Ledge must feel like an extension of Apple's macOS hardware and native System Settings/Control Center—never like a web dashboard or AI-generated template.

## 1. Surface & Hardware Continuity
- **Base Fill:** Pure `#000000` (100% opaque black) in both closed and expanded states so the software notch is indistinguishable from the physical camera housing.
- **Edge Definition (Expanded Only):** A `0.5pt` inner stroke of `Color.white.opacity(0.08)` so the expanded tray separates cleanly from dark wallpapers without looking like a glowing neon border.
- **Shadow (Expanded Only):** Soft, realistic ambient shadow (`color: .black.opacity(0.45), radius: 18, y: 8`). Never colored shadows.
- **Shape Geometry:**
  - Top corners: **Concave outward-flaring ear fillets** (`6pt–8pt` radius) flush against `y = 0` so the shape melts into the top bezel.
  - Bottom corners: **Continuous squircle** (`style: .continuous`), `10pt` radius when closed/wing-expanded, `20pt` radius when fully expanded.

## 2. Typography & Hierarchy
- Use native `.system(...)` (SF Pro) exclusively.
- **Strict Monospace Digits:** Apply `.monospacedDigit()` to all countdowns (`14m`, `02:15`), event times (`2:30 PM`), and media timestamps.
- **Type Scale:**
  - Wing / Pill Label: `11pt`, `.medium`, `white.opacity(0.90)`
  - Tray Section Header: `10pt`, `.semibold`, uppercase, tracking `+0.6`, `white.opacity(0.40)`
  - Primary Row Title: `13pt`, `.medium`, `white.opacity(0.95)`, `lineLimit(1)`
  - Secondary Metadata: `11.5pt`, `.regular`, `white.opacity(0.55)`

## 3. Color Discipline
- **No decorative gradients.** No purple, cyan, or multi-stop "AI" accents.
- **Semantic Color Only:**
  - Calendar Event Dot / Bar: Actual `Color(cgColor: event.calendar.cgColor)` (`6pt` circle or `2.5pt × 14pt` pill).
  - Urgent / Overdue To-Do: `#F59E0B` (amber) dot at `85%` opacity.
  - Completed To-Do: `white.opacity(0.28)` with strikethrough.
  - Now Playing Progress Track: `white.opacity(0.14)` track with `white.opacity(0.85)` fill (or subtle album-art dominant color).

## 4. Spatial Grid & Density
- **Grid:** Strict `4pt` / `8pt` multiples (`4, 8, 12, 16, 20`).
- **Expanded Tray Dimensions:** Width `380pt–420pt`, outer padding `14pt`, row vertical spacing `6pt`.
- **Density Cap:** Show at most **3 upcoming events** and **4 due/active to-dos** in the main tray (with subtle scroll if more). Never cram weather, CPU stats, clipboard, or extra widgets into the primary view.

## 5. Motion & Physics
- **Single Unified Spring:** `Animation.spring(response: 0.34, dampingFraction: 0.82)` for notch expansion, collapse, and state transitions.
- **Hover Micro-Feedback:** Subtle `white.opacity(0.08)` row highlight (`6pt` continuous radius) on hover—no scale-up jumping.
- **Accessibility:** Respect `@Environment(\.accessibilityReduceMotion)` by falling back to a `0.18s` ease-out opacity/frame transition.

## 6. Banned Patterns (Never Generate)
- Emojis anywhere in UI labels or empty states (use crisp SF Symbols with `.symbolRenderingMode(.hierarchical)` at `12pt–14pt`).
- "Glowing" animated borders or pulsing rings.
- Rounded-rectangle-inside-rounded-rectangle nested card soup (use clean hairline dividers `white.opacity(0.07)` or subtle tonal rows instead).
