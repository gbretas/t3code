import CoreGraphics
import Foundation
// key <pid> code[s] ...
let a = CommandLine.arguments; let pid = pid_t(a[1])!
for t in a.dropFirst(2) {
  let shift = t.hasSuffix("s"); let code = CGKeyCode(shift ? String(t.dropLast()) : t)!
  for down in [true, false] {
    let e = CGEvent(keyboardEventSource: CGEventSource(stateID: .privateState), virtualKey: code, keyDown: down)!
    e.flags = shift ? .maskShift : []; e.postToPid(pid); usleep(40000)
  }
  usleep(60000)
}
