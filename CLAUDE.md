macOS/Swift rules (MUST unless noted):
SWIFT: Swift 6 strict concurrency. async/await, no new completion handlers. Sendable value types. No !, try!, as!, or print (use Logger). Follow Swift API Design Guidelines.
ARCH: Views hold no logic. Inject dependencies through init and protocols; no singletons. Keep DTOs, domain models and display models separate.
PLATFORM: Follow the HIG and use SF Symbols. Support Dynamic Type, VoiceOver labels, Reduce Motion and AA contrast. Use leading/trailing, never left/right. No personal data in logs.
TESTS: Swift Testing for ViewModels and services, with protocol mocks. Previews for every screen.
DONE = builds and tests pass.
TOOLS: Prefer to edit and create files without Python unless doing so would unnecessarily increase token usage
