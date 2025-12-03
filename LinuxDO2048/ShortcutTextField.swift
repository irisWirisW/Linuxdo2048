//
//  ShortcutTextField.swift
//  LinuxDO2048
//
//  让 NSTextField 支持 Ctrl+A / Ctrl+X / Ctrl+C / Ctrl+V
//  （在 macOS 上默认是 Command+A / Command+V）
//

import AppKit

class ShortcutTextField: NSTextField {

  override func performKeyEquivalent(with event: NSEvent) -> Bool {
    guard event.type == .keyDown else {
      return super.performKeyEquivalent(with: event)
    }

    // 只关心 Command 快捷键（不影响其它组合）
    let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
    let isCommand = flags.contains(.command)
    guard isCommand, let chars = event.charactersIgnoringModifiers?.lowercased() else {
      return super.performKeyEquivalent(with: event)
    }

    switch chars {
    case "a":
      NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: self)
      return true
    case "x":
      NSApp.sendAction(#selector(NSText.cut(_:)), to: nil, from: self)
      return true
    case "c":
      NSApp.sendAction(#selector(NSText.copy(_:)), to: nil, from: self)
      return true
    case "v":
      NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: self)
      return true
    default:
      return super.performKeyEquivalent(with: event)
    }
  }
}
