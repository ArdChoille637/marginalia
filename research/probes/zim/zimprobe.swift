// ZIM probe (dev tooling, Swift only): list entries matching substrings, or extract one entry by index.
// usage: swift zimprobe.swift <file.zim> find <substr>...   |   swift zimprobe.swift <file.zim> get <entryIndex>
import Foundation

let args = CommandLine.arguments
let fh = FileHandle(forReadingAtPath: args[1])!
func read(_ off: UInt64, _ n: Int) -> Data { try! fh.seek(toOffset: off); return fh.readData(ofLength: n) }
func u16(_ d: Data, _ i: Int) -> UInt16 { d.withUnsafeBytes { UInt16(littleEndian: $0.loadUnaligned(fromByteOffset: i, as: UInt16.self)) } }
func u32(_ d: Data, _ i: Int) -> UInt32 { d.withUnsafeBytes { UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: i, as: UInt32.self)) } }
func u64(_ d: Data, _ i: Int) -> UInt64 { d.withUnsafeBytes { UInt64(littleEndian: $0.loadUnaligned(fromByteOffset: i, as: UInt64.self)) } }

let h = read(0, 80)
precondition(u32(h, 0) == 0x044D495A, "not a ZIM file")
let entryCount = Int(u32(h, 24)), clusterCount = Int(u32(h, 28))
let urlPtrPos = u64(h, 32), clusterPtrPos = u64(h, 48)
let urlPtrs = read(urlPtrPos, entryCount * 8)
let clusterPtrs = read(clusterPtrPos, (clusterCount + 1) * 8)

struct Dirent { var mime: UInt16; var ns: Character; var redirect: UInt32?; var cluster: UInt32; var blob: UInt32; var url: String; var title: String }
func dirent(_ i: Int) -> Dirent {
  let d = read(u64(urlPtrs, i * 8), 2048)
  let mime = u16(d, 0); let ns = Character(UnicodeScalar(d[d.startIndex + 3]))
  var p = 8; var redirect: UInt32? = nil; var cl: UInt32 = 0, bl: UInt32 = 0
  if mime == 0xFFFF { redirect = u32(d, 8); p = 12 } else { cl = u32(d, 8); bl = u32(d, 12); p = 16 }
  func cstr() -> String { let b = d.startIndex + p; var e = b; while e < d.endIndex && d[e] != 0 { e += 1 }; p = e - d.startIndex + 1; return String(decoding: d[b..<e], as: UTF8.self) }
  let url = cstr(); var title = cstr(); if title.isEmpty { title = url }
  return Dirent(mime: mime, ns: ns, redirect: redirect, cluster: cl, blob: bl, url: url, title: title)
}

if args[2] == "find" {
  let needles = args.dropFirst(3).map { $0.lowercased() }
  var hits = 0
  for i in 0..<entryCount {
    let e = dirent(i)
    let hay = (e.url + " | " + e.title).lowercased()
    if needles.allSatisfy({ hay.contains($0) }) { print("\(i)\t\(e.ns)\t\(e.mime)\t\(e.url)\t\(e.title)"); hits += 1; if hits > 60 { break } }
  }
  FileHandle.standardError.write("entries=\(entryCount) clusters=\(clusterCount) hits=\(hits)\n".data(using: .utf8)!)
} else if args[2] == "get" {
  var e = dirent(Int(args[3])!)
  while let r = e.redirect { e = dirent(Int(r)) }
  let start = u64(clusterPtrs, Int(e.cluster) * 8), end = u64(clusterPtrs, Int(e.cluster + 1) * 8)
  let raw = read(start, Int(end - start))
  let info = raw[raw.startIndex]; let comp = info & 0x0F; let ext = (info & 0x10) != 0
  var body = raw.dropFirst()
  if comp == 5 || comp == 4 {
    let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("zimcl-\(e.cluster)")
    try! Data(body).write(to: tmp)
    let p = Process(); p.executableURL = URL(fileURLWithPath: comp == 5 ? "/opt/homebrew/bin/zstd" : "/opt/homebrew/bin/xz")
    p.arguments = ["-d", "-c", "-q", tmp.path]; let out = Pipe(); p.standardOutput = out; p.standardError = FileHandle.nullDevice
    try! p.run(); let dec = out.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
    try? FileManager.default.removeItem(at: tmp); body = dec[...]
  }
  let b = Data(body); let w = ext ? 8 : 4
  func off(_ k: Int) -> Int { ext ? Int(u64(b, k * w)) : Int(u32(b, k * w)) }
  let s = off(Int(e.blob)), t = off(Int(e.blob) + 1)
  FileHandle.standardOutput.write(b[s..<t])
}
