# XRBrowser — Project Reference

> Claude Code reference document. Keep this up-to-date as the codebase evolves.

---

## Goal

Native iOS PoC (Swift 5.9, UIKit + WKWebView, iOS 16+, no third-party deps) that:

- Renders a full-screen browser on **XR glasses** connected via USB-C (external display)
- Accepts **Bluetooth mouse/trackpad** on the iPhone — maps pointer to cursor on glasses
- Draws a **custom cursor** (CAShapeLayer) on the external screen
- Routes clicks and scroll as **real JS events** (MouseEvent, WheelEvent) into WKWebView
- Shows a minimal **control panel** on the iPhone (URL bar, back/forward/reload)

**Build tool**: XcodeGen — `project.yml` → `xcodegen generate` → `.xcodeproj` (do not commit `.xcodeproj`)

---

## Architecture

```
XRBrowser/
├── project.yml                          ← XcodeGen spec
└── XRBrowser/
    ├── App/
    │   ├── AppDelegate.swift            ← owns BrowserState singleton, routes scene configs
    │   └── SceneDelegate.swift          ← single delegate; branches on session.role
    ├── Domain/
    │   └── BrowserState.swift           ← @MainActor ObservableObject; shared URL/nav/load state
    ├── Display/
    │   ├── ExternalDisplayManager.swift ← @MainActor singleton; owns external UIWindow strongly
    │   ├── ExternalBrowserViewController.swift  ← embeds BrowserVC + CursorOverlayView
    │   └── CursorOverlayView.swift      ← CAShapeLayer cursor; isUserInteractionEnabled=false
    ├── Input/
    │   └── PointerInputHandler.swift    ← hover/tap/pan → coordinate mapping → JS injection
    ├── Browser/
    │   └── BrowserViewController.swift  ← WKWebView, KVO progress, JS injection, nav/ui delegates
    └── PhoneUI/
        └── ControlPanelViewController.swift  ← iPhone UI: URL bar, progress bar, nav buttons, status
```

---

## File Reference

### `App/AppDelegate.swift`

- Owns `let browserState = BrowserState()` (single shared instance)
- `application(_:configurationForConnecting:options:)` returns config `"Main"` or `"External"` based on `session.role`; sets `delegateClass = SceneDelegate.self`

### `App/SceneDelegate.swift`

- Single delegate handles both roles:
  - `.windowApplication` → `ControlPanelViewController` on iPhone
  - `.windowExternalDisplayNonInteractive` → `ExternalBrowserViewController` on glasses + `ExternalDisplayManager.shared.attach(...)`
- `sceneDidDisconnect` → `ExternalDisplayManager.shared.detach()`

### `Domain/BrowserState.swift`

- `@MainActor final class BrowserState: ObservableObject`
- `@Published`: `currentURL`, `canGoBack`, `canGoForward`, `isLoading`, `loadingProgress`, `navigationError`
- `PassthroughSubject` publishers: `navigatePublisher`, `goBackPublisher`, `goForwardPublisher`, `reloadPublisher`, `stopPublisher`
- `func navigate(to urlString: String)` — prepends `https://` if no `://`; clears `navigationError`

### `Display/ExternalDisplayManager.swift`

- `@MainActor` singleton; strongly retains `externalWindow: UIWindow?` and `externalBrowserVC: ExternalBrowserViewController?`
- `CurrentValueSubject<Bool, Never>` → `isConnectedPublisher`
- `attach(window:viewController:)` / `detach()` called from `SceneDelegate`
- Registers `UIScreen.didConnect/didDisconnectNotification` as legacy fallback

### `Display/ExternalBrowserViewController.swift`

- Embeds `BrowserViewController` as child VC (fills full bounds, no safe area)
- `CursorOverlayView` layered above, `isUserInteractionEnabled = false`
- Exposes `browserVC` and `cursorOverlay` for `PointerInputHandler`
- Loads `https://google.com` on `viewDidLoad`

### `Display/CursorOverlayView.swift`

- `CAShapeLayer` — 12pt white circle, 1pt dark border, drop shadow
- `moveCursor(to:)` uses `CATransaction.setDisableActions(true)` — zero-lag, no animation trail at 120Hz

### `Browser/BrowserViewController.swift`

- `WKWebView` with desktop Safari user-agent
- **KVO** on `webView.estimatedProgress` → `browserState.loadingProgress`; on `webView.isLoading` → `browserState.isLoading` (uses `Task { @MainActor in }` wrapper to hop to main actor)
- Subscribes to all `BrowserState` publishers (`navigate`, `goBack`, `goForward`, `reload`, `stop`)
- `WKNavigationDelegate`: updates `currentURL`, `canGoBack`, `canGoForward`; implements `didFail` / `didFailProvisionalNavigation` → sets `browserState.navigationError` (ignores `NSURLErrorCancelled`)
- `injectPointerEvent(type:at:)` / `injectScrollEvent(at:deltaX:deltaY:)` — guard `point.x.isFinite && point.y.isFinite` before `evaluateJavaScript`

### `Input/PointerInputHandler.swift`

- `@MainActor final class PointerInputHandler: NSObject`
- Init: `(browserVC:, cursorOverlay:, externalBounds:)`
- `attach(to view: UIView)` adds three recognizers (all `cancelsTouchesInView = false`), stores them in `attachedRecognizers`
  - `UIHoverGestureRecognizer` → `handleHover` → `moveCursor` + inject `mousemove`
  - `UITapGestureRecognizer` → `handleTap` → inject `mousedown` / `mouseup` / `click`
  - `UIPanGestureRecognizer` (`.allowedScrollTypesMask = .all`) → `handleScroll` → inject `wheel`
- `deinit` removes all recognizers from `attachedView` (prevents accumulation on reconnect)
- `mapToExternal(_:in:)` reads `view.bounds` live — never stale after rotation
- Scroll deltas clamped to ±300pt per event to prevent wild page jumps
- `UIGestureRecognizerDelegate.shouldRecognizeSimultaneously` returns `true` so tap + pan co-fire

### `PhoneUI/ControlPanelViewController.swift`

- Dark background iPhone UI; all programmatic (no Storyboard)
- **Progress bar**: `UIProgressView` under URL bar, driven by `browserState.$loadingProgress`; hidden when not loading
- **Stop/Reload toggle**: button shows `"✕"` while `isLoading`, `"↺"` otherwise; tapping calls `browserState.stop()` or `reload()`
- **URL field**: `clearButtonMode = .whileEditing`; error flash (red background + error placeholder for 3s) on `browserState.$navigationError`
- **Pointer hint label**: hidden by default; shown only when glasses are connected
- `observeExternalDisplay()`: listens to `ExternalDisplayManager.shared.isConnectedPublisher`; nils `pointerInputHandler` on disconnect so it is recreated fresh on reconnect
- `setupPointerHandler()` guarded by `pointerInputHandler == nil`

---

## Key Patterns & Constraints

| Pattern | Where | Why |
| --- | --- | --- |
| `@MainActor` on class | All domain/UI classes | All UIKit/WKWebView access must be on main thread |
| `CATransaction.setDisableActions(true)` | CursorOverlayView | Instant cursor position — no 1-frame trail at 120Hz |
| Live `view.bounds` in gesture handler | PointerInputHandler | Stays correct after rotation; cached bounds go stale |
| `cancelsTouchesInView = false` | All 3 gesture recognizers | Doesn't block WKWebView scroll |
| `gestureRecognizer shouldRecognizeSimultaneouslyWith` → `true` | PointerInputHandler | Tap + pan can fire together |
| Strong `externalWindow` in ExternalDisplayManager | ExternalDisplayManager | External `UIWindow` deallocates without strong ref |
| `pointerInputHandler = nil` on disconnect | ControlPanelViewController | `guard pointerInputHandler == nil` prevents double-attach |
| `deinit` removes gesture recognizers | PointerInputHandler | Prevents accumulation across disconnect/reconnect cycles |
| KVO with `Task { @MainActor in }` | BrowserViewController | Hop from KVO callback thread to main actor safely |
| Scroll delta clamping (±300pt) | PointerInputHandler | Prevents page teleportation from fast trackpad swipes |
| Ignore `NSURLErrorCancelled` in error delegates | BrowserViewController | Stop button cancels navigation — not a user-visible error |

---

## Build & Run

```bash
# One-time setup
brew install xcodegen

# After any project.yml or source changes
cd /path/to/xr-glasses-browser-ios-swift
xcodegen generate

# Simulator build (control panel only — no external display in sim)
xcodebuild -scheme XRBrowser \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro Max' \
  build

# Device
# Open XRBrowser.xcodeproj → select iPhone 16 Pro Max → Run
```

---

## Testing Checklist

| Test | Expected |
| --- | --- |
| Build | No warnings or errors |
| Launch without glasses | Status: "Connect XR glasses via USB-C", pointer hint hidden |
| Connect glasses | Status turns green, pointer hint appears |
| Navigate to URL | Progress bar animates 0→1, disappears on load |
| Navigate during load | Button shows ✕; tap ✕ stops load, reverts to ↺ |
| Invalid URL (`xyz.notreal`) | URL bar flashes red, placeholder shows error 3s |
| Hover mouse over iPhone screen | Cursor moves on glasses |
| Click | Links and buttons respond on the external display |
| Two-finger scroll / mouse wheel | Page scrolls; fast swipes don't teleport |
| Disconnect glasses mid-session | Status resets, pointer hint hides |
| Reconnect glasses | Cursor works again, no doubled gesture events |

---

## Not in Scope (PoC Limits)

- Tab management, bookmarks, history UI
- Gestures for back/forward navigation
- App Store entitlements, privacy manifest
- Unit or UI tests
- Certificate pinning / network security beyond WKWebView defaults
