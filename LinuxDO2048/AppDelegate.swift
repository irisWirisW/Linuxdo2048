//
//  AppDelegate.swift
//  LinuxDO2048
//

import AppKit

class AppDelegate: NSObject, NSApplicationDelegate {

  private lazy var window: NSWindow = {
    let window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 600, height: 700),
      styleMask: [.miniaturizable, .closable, .titled],
      backing: .buffered,
      defer: false
    )
    window.center()
    window.title = "LinuxDO 2048"
    window.contentViewController = viewController
    return window
  }()

  private lazy var viewController: ViewController = {
    return ViewController()
  }()

  func applicationDidFinishLaunching(_ aNotification: Notification) {
    // Insert code here to initialize your application
    window.makeKeyAndOrderFront(nil)
  }

  func applicationWillTerminate(_ aNotification: Notification) {
    // Insert code here to tear down your application
  }

  func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}
