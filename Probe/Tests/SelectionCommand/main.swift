import Foundation

func check(_ value: @autoclosure () -> Bool, _ message: String) { precondition(value(), message) }
let launch = Date(timeIntervalSince1970: 10)
let source = SelectionCommandIdentity(pid: 42, launchDate: launch)
check(source.matches(pid: 42, launchDate: launch), "same source remains eligible")
check(!source.matches(pid: 43, launchDate: launch), "foreground process switch rejects command")
check(!source.matches(pid: 42, launchDate: launch.addingTimeInterval(1)), "PID reuse rejects command")
let window = SelectionWindowIdentity(captured: "PDF window A")
check(window.matches(current: "PDF window A"), "original focused window accepted")
check(!window.matches(current: "window B"), "another window cannot provide copy result")
check(!window.matches(current: nil), "lost captured window fails closed")
check(SelectionWindowIdentity<String>(captured: nil).matches(current: nil), "unsupported window attribute makes no window claim")
// Use the same action router as finishCapture. The fake action represents cache/HTTP entry.
for origin in [SelectionTextOrigin.accessibility, .scopedAccessibility, .clipboard] {
    var entries = 0
    origin.analyzeAutomaticallyIfAllowed(requested: false, text: "example") { entries += 1 }
    origin.analyzeAutomaticallyIfAllowed(requested: true, text: "") { entries += 1 }
    check(entries == 0, "diagnostics and failed captures must remain offline")
    origin.analyzeAutomaticallyIfAllowed(requested: true, text: "example") { entries += 1 }
    check(entries == 1, "a successful translation capture starts analysis once")
}
print("Selection command source, window and automatic analysis checks passed")
