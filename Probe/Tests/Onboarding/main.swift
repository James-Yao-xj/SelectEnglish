import Foundation

func check(_ condition: @autoclosure () -> Bool, _ message: String) {
    precondition(condition(), message)
}

check(OnboardingPolicy.shouldShowAutomatically(hasSeenHelp: false, endpoint: nil, model: nil, keyOrigin: nil),
      "a fresh unconfigured installation opens help")
check(!OnboardingPolicy.shouldShowAutomatically(hasSeenHelp: true, endpoint: nil, model: nil, keyOrigin: nil),
      "closing help or later removing configuration does not repeat onboarding")
check(!OnboardingPolicy.shouldShowAutomatically(hasSeenHelp: false, endpoint: "https://example.invalid/v1/chat/completions", model: "test", keyOrigin: "https://example.invalid"),
      "an existing configured installation remains menu-bar-only without a prior onboarding flag")
for preferences in [("https://example.invalid", nil, nil), (nil, "test", nil), (nil, nil, "https://example.invalid")] as [(String?, String?, String?)] {
    check(!OnboardingPolicy.shouldShowAutomatically(hasSeenHelp: false, endpoint: preferences.0, model: preferences.1, keyOrigin: preferences.2),
          "partial setup is sufficient to keep an existing installation quiet")
}
print("Onboarding: fresh, seen, configured, and partial-setup decisions passed")

// No windows or permission calls. Observe the real Foundation timer's lifetime.
let polling = DiagnosticPolling()
func update(_ help: Bool, _ diagnostics: Bool) {
    polling.update(helpVisible: help, diagnosticsVisible: diagnostics) { _ in }
}
update(false, false)
check(polling.timer == nil, "no polling at quiet startup")
update(true, false)
let first = polling.timer!
check(first.isValid && first.timeInterval == 1, "first reporting window starts one-second polling")
update(true, true)
update(false, true)
check(polling.timer === first && first.isValid, "second window shares polling and survives first closing")
update(false, false)
check(!first.isValid && polling.timer == nil, "no periodic wakeups after both windows close")
update(false, true)
let second = polling.timer!
update(true, false)
check(second !== first && polling.timer === second && second.isValid, "reopen and switch reporting windows")
polling.stop()
polling.stop()
check(!second.isValid && polling.timer == nil, "termination is idempotent")
print("Diagnostic polling: shared timer, close, reopen and shutdown passed")
