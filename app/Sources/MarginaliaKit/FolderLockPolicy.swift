import Foundation

/// Something that happened while a locked folder was open (DECISIONS 2026-12-04, "Lock and encrypt a folder").
/// The app asks `FolderLockPolicy.shouldRelock` after each one.
public enum RelockEvent: Sendable, Equatable {
  /// No typing, clicking or file change in Marginalia for this many minutes (checked once a minute).
  case idle(minutes: Double)
  /// The Mac is going to sleep.
  case macWillSleep
  /// The screen was locked (⌃⌘Q, hot corner, or the screen saver asking for the password).
  case screenLocked
  /// Marginalia is quitting.
  case appQuitting
}

/// When an open locked folder closes again. Relocking unmounts the encrypted disk image, so the files disappear
/// from Marginalia, Finder and Obsidian until Touch ID unlocks them again.
public enum FolderLockPolicy {
  /// Minutes of idle time before relocking. Settings can change it.
  public static let defaultIdleMinutes: Double = 15

  /// true = lock the folder now.
  public static func shouldRelock(after event: RelockEvent, idleLimit: Double = defaultIdleMinutes) -> Bool {
    // TODO(human): decide which events relock the folder.
    // Placeholder until then: relock on everything except idle time under the limit.
    if case .idle(let minutes) = event { return minutes >= idleLimit }
    return true
  }
}
