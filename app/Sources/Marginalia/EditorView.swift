import AppKit
import MarginaliaKit
import SwiftUI

/// The writing surface: AppKit NSTextView on TextKit 2 (ARCHITECTURE: Editor), plain Markdown text.
/// Nothing in here composes text: Writing Tools, inline predictions, autocorrect and text replacement are off.
struct EditorView: NSViewRepresentable {
  let text: String
  let loadToken: UUID
  let style: EditorStyle
  let onChange: (String) -> Void

  func makeCoordinator() -> Coordinator { Coordinator(onChange: onChange) }

  func makeNSView(context: Context) -> NSScrollView {
    let tv = PageTextView(usingTextLayoutManager: true)
    tv.isRichText = false
    tv.importsGraphics = false
    tv.allowsUndo = true
    tv.usesFindBar = true
    tv.isIncrementalSearchingEnabled = true
    tv.writingToolsBehavior = .none           // SPEC §4: the OS doesn't compose either
    tv.inlinePredictionType = .no
    tv.isAutomaticSpellingCorrectionEnabled = false
    tv.isAutomaticTextReplacementEnabled = false
    tv.isAutomaticTextCompletionEnabled = false
    tv.isGrammarCheckingEnabled = false
    tv.isContinuousSpellCheckingEnabled = false // a setting (macOS draws it red; SPEC: no red)
    tv.isAutomaticQuoteSubstitutionEnabled = false
    tv.isAutomaticDashSubstitutionEnabled = false
    tv.isVerticallyResizable = true
    tv.isHorizontallyResizable = false
    tv.autoresizingMask = [.width]
    tv.minSize = .zero
    tv.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
    tv.textContainer?.widthTracksTextView = true
    tv.setAccessibilityLabel("Document text")
    tv.delegate = context.coordinator

    let sv = NSScrollView()
    sv.hasVerticalScroller = true
    sv.autohidesScrollers = true
    sv.borderType = .noBorder
    sv.drawsBackground = true
    sv.automaticallyAdjustsContentInsets = false
    sv.documentView = tv
    context.coordinator.textView = tv
    sv.postsFrameChangedNotifications = true
    NotificationCenter.default.addObserver(context.coordinator, selector: #selector(Coordinator.scrollViewResized(_:)),
                                           name: NSView.frameDidChangeNotification, object: sv)
    return sv
  }

  func updateNSView(_ sv: NSScrollView, context: Context) {
    guard let tv = sv.documentView as? PageTextView else { return }
    let c = context.coordinator
    c.onChange = onChange
    let styleChanged = c.style != style
    c.style = style
    if c.loadToken != loadToken {
      c.loadToken = loadToken
      c.lastFocus = nil
      tv.string = text
      tv.undoManager?.removeAllActions()
      tv.setSelectedRange(NSRange(location: 0, length: 0))
      c.applyStyle(tv, scrollView: sv)
      tv.scroll(.zero)
      tv.window?.makeFirstResponder(tv)
    } else if styleChanged {
      c.lastFocus = nil
      c.applyStyle(tv, scrollView: sv)
    }
  }

  @MainActor final class Coordinator: NSObject, NSTextViewDelegate {
    var onChange: (String) -> Void
    var loadToken: UUID?
    var style: EditorStyle?
    weak var textView: PageTextView?
    var lastFocus: NSRange?

    init(onChange: @escaping (String) -> Void) { self.onChange = onChange }

    func applyStyle(_ tv: PageTextView, scrollView sv: NSScrollView) {
      guard let style else { return }
      let paper = NSColor(hex: style.theme.paper)
      sv.backgroundColor = paper
      tv.backgroundColor = paper
      tv.insertionPointColor = NSColor(hex: style.theme.mark)
      tv.selectedTextAttributes = [.backgroundColor: NSColor(hex: style.theme.markSoft)]
      tv.columnWidth = CGFloat(style.columnWidth)
      tv.recenter()
      let attrs = baseAttributes(style)
      tv.typingAttributes = attrs
      if let ts = tv.textStorage, ts.length > 0 {
        ts.beginEditing()
        ts.setAttributes(attrs, range: NSRange(location: 0, length: ts.length))
        ts.endEditing()
      }
      lastFocus = nil   // colours were just reset, so focus must be redrawn
      tv.isContinuousSpellCheckingEnabled = style.spelling
      updateInsets(sv)
      updateFocus(tv)
      if style.typewriter { centerCaret(tv) }
    }

    /// Typewriter mode needs room above the first line and below the last, so either can sit mid-window.
    /// Recomputed whenever the window resizes (at launch the view has no size yet).
    func updateInsets(_ sv: NSScrollView) {
      let half = style?.typewriter == true ? max(0, sv.frame.height / 2) : 0
      if sv.contentInsets.top != half || sv.contentInsets.bottom != half {
        sv.contentInsets = NSEdgeInsets(top: half, left: 0, bottom: half, right: 0)
      }
    }

    @objc func scrollViewResized(_ n: Notification) {
      guard let sv = n.object as? NSScrollView, let tv = textView else { return }
      updateInsets(sv)
      if style?.typewriter == true { centerCaret(tv) }
    }

    func baseAttributes(_ s: EditorStyle) -> [NSAttributedString.Key: Any] {
      let p = NSMutableParagraphStyle()
      p.lineHeightMultiple = CGFloat(s.lineHeight)
      return [.font: s.font, .foregroundColor: NSColor(hex: s.theme.ink), .paragraphStyle: p]
    }

    /// Focus mode: dim everything except the paragraph you're in.
    func updateFocus(_ tv: NSTextView) {
      guard let style, let ts = tv.textStorage else { return }
      let ink = NSColor(hex: style.theme.ink)
      let whole = NSRange(location: 0, length: ts.length)
      guard style.focus, ts.length > 0 else {
        if lastFocus != nil { ts.addAttribute(.foregroundColor, value: ink, range: whole); lastFocus = nil }
        return
      }
      let para = paragraphRange(in: ts.string as NSString, at: tv.selectedRange().location)
      if para == lastFocus { return }
      ts.beginEditing()
      ts.addAttribute(.foregroundColor, value: ink.withAlphaComponent(0.28), range: whole)
      ts.addAttribute(.foregroundColor, value: ink, range: para)
      ts.endEditing()
      lastFocus = para
    }

    /// Typewriter scrolling: keep the caret's line in the middle of the window.
    func centerCaret(_ tv: NSTextView) {
      DispatchQueue.main.async {
        guard let sv = tv.enclosingScrollView, let win = tv.window else { return }
        let screen = tv.firstRect(forCharacterRange: tv.selectedRange(), actualRange: nil)
        guard screen != .zero else { return }
        let inView = tv.convert(win.convertFromScreen(screen), from: nil)
        let clip = sv.contentView
        let maxY = max(0, tv.frame.height + sv.contentInsets.bottom - clip.bounds.height)
        let y = min(max(-sv.contentInsets.top, inView.midY - clip.bounds.height / 2), maxY)
        clip.setBoundsOrigin(NSPoint(x: clip.bounds.origin.x, y: y))
        sv.reflectScrolledClipView(clip)
      }
    }

    func textDidChange(_ n: Notification) {
      guard let tv = n.object as? NSTextView else { return }
      onChange(tv.string)
      lastFocus = nil
      updateFocus(tv)
    }

    func textViewDidChangeSelection(_ n: Notification) {
      guard let tv = n.object as? NSTextView else { return }
      updateFocus(tv)
      if style?.typewriter == true { centerCaret(tv) }
    }
  }
}

/// Keeps the text in a centred column of fixed width, however wide the window is.
final class PageTextView: NSTextView {
  var columnWidth: CGFloat = 680

  override func setFrameSize(_ newSize: NSSize) {
    super.setFrameSize(newSize)
    recenter()
  }

  func recenter() {
    let side = max(28, (bounds.width - columnWidth) / 2)
    if abs(textContainerInset.width - side) > 0.5 || textContainerInset.height != 56 {
      textContainerInset = NSSize(width: side, height: 56)
    }
  }
}
