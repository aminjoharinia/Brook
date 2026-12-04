import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    // `run.sh` / `ab.sh` launch with `--hidden`: the window must still be
    // on screen (a never-shown window stalls the run), so it is made fully
    // transparent, click-through, and the app is kept out of the Dock.
    if CommandLine.arguments.contains("--hidden") {
      self.alphaValue = 0
      self.ignoresMouseEvents = true
      NSApp.setActivationPolicy(.accessory)
    }

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
