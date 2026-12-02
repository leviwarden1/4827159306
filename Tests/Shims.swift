import Foundation

// Minimal stand-ins so the real Store compiles where Apple's Combine framework is unavailable (Linux).
// On Apple platforms these are not compiled and the genuine types are used.
#if !canImport(Combine)
protocol ObservableObject: AnyObject {}
@propertyWrapper struct Published<Value> {
    var wrappedValue: Value
    init(wrappedValue: Value) { self.wrappedValue = wrappedValue }
}
#endif

/// Counting assertion used by the 2.1+ suites. A failure stops the run with the message.
nonisolated(unsafe) var checksPassed = 0
func check(_ condition: @autoclosure () -> Bool, _ message: String, file: StaticString = #file, line: UInt = #line) {
    if !condition() { fatalError("FAILED: \(message)", file: file, line: line) }
    checksPassed += 1
}
func section(_ name: String, _ body: () throws -> Void) rethrows {
    let before = checksPassed; try body(); print("\(checksPassed - before) \(name) checks passed")
}
