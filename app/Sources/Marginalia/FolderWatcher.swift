import CoreServices
import Foundation

/// Tells the app when files change in the writing folder (Obsidian, Finder, sync), via FSEvents.
/// Calls back on the main queue with the changed paths, at most twice a second.
final class FolderWatcher {
  private var stream: FSEventStreamRef?
  private let onChange: ([String]) -> Void

  init?(url: URL, onChange: @escaping ([String]) -> Void) {
    self.onChange = onChange
    var ctx = FSEventStreamContext(version: 0, info: nil, retain: nil, release: nil, copyDescription: nil)
    ctx.info = Unmanaged.passUnretained(self).toOpaque()
    let callback: FSEventStreamCallback = { _, info, count, paths, _, _ in
      guard let info else { return }
      let me = Unmanaged<FolderWatcher>.fromOpaque(info).takeUnretainedValue()
      let arr = unsafeBitCast(paths, to: NSArray.self) as? [String] ?? []
      me.onChange(Array(arr.prefix(count)))
    }
    let flags = FSEventStreamCreateFlags(kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagFileEvents)
    guard let s = FSEventStreamCreate(nil, callback, &ctx, [url.path] as CFArray,
                                      FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 0.5, flags) else { return nil }
    stream = s
    FSEventStreamSetDispatchQueue(s, DispatchQueue.main)
    FSEventStreamStart(s)
  }

  deinit {
    if let s = stream {
      FSEventStreamStop(s)
      FSEventStreamInvalidate(s)
      FSEventStreamRelease(s)
    }
  }
}
