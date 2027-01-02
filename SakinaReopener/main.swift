import AppKit

let reopener = Reopener(helper: .main)
if reopener == nil { NSLog("The helper is not inside Sakina") }
reopener?.start()
RunLoop.main.run()
