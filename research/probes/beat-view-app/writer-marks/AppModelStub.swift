import Foundation
import MarginaliaKit

/// Harness stand-in for the app's AppModel: only what BeatModel reads.
@MainActor final class AppModel: ObservableObject {
  var workspace: Workspace?
  var files: [DocFile] = []
  var selected: DocFile?
  var db: AppDatabase?
  var text = ""
}
