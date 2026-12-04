// Clipboard History's media in Swift, the port of plugins/clipboard/manager/media.lua and
// preview.lua, step 6.5b of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-CLIPBOARD.md. Every file lands
// where the Lua layer puts it, so the history file and its media stay one store whichever side
// serves the clipboard:
//
//   img-<id>.png and prev-<id>.png   beside history.json, an image's full copy and its preview
//   thumbs/thumb-<id>.png            an image's row thumbnail
//   files/<id>/<basename>            a frozen copy of a copied file, its own directory per copy
//   files/prev-<id>.png              a copied file's preview
//
// A file is frozen, copied into the store, when it is at most maxFileSnapshot, and linked, only its
// path kept, when it is larger or a folder. The frozen bytes are bounded by maxSnapshotBytes, the
// oldest going first: a file demotes to a link and keeps its row and preview, and an image, which
// has no original to fall back to, leaves whole.
//
// The previews are drawn natively where Hammerspoon runs sips and ffmpeg: ImageIO for a raster
// image or an icns, Core Graphics for a pdf's first page, and AVFoundation for a frame of a video,
// so the app needs none of those tools. A video's frame is boxed to the edge like any other
// preview, where ffmpeg capped only its width.
//
// Nothing here deletes a path outside the store's own directory, whatever an entry says, so an
// entry carried in from elsewhere can never take a file of a person's with it.

import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// The clipboard's numbers, the Lua defaults, docs/DESIGN-APP-CLIPBOARD.md Settings.
public struct CBLimits: Sendable {
  public var maxEntries = 1000
  public var maxFileSnapshot = 10 * 1024 * 1024
  public var maxSnapshotBytes = 2 * 1024 * 1024 * 1024
  public var thumbEdge = 64
  public var previewEdge = 500

  public init() {}
}

public struct CBMedia: Sendable {
  public let dataDir: URL
  public let limits: CBLimits

  public init(dataDir: URL, limits: CBLimits = CBLimits()) {
    self.dataDir = dataDir.standardizedFileURL
    self.limits = limits
  }

  public var thumbDir: URL { dataDir.appendingPathComponent("thumbs") }
  public var filesDir: URL { dataDir.appendingPathComponent("files") }
  public var stageDir: URL { dataDir.appendingPathComponent("stage") }

  // The extension sets of plugins/clipboard/manager/util.lua.
  public static let rasterExt: Set<String> = ["png", "jpg", "jpeg", "gif", "bmp", "tiff", "tif", "heic", "webp"]
  public static let videoExt: Set<String> = ["mp4", "mov", "m4v", "avi", "mkv", "webm", "flv", "wmv", "mpg", "mpeg",
    "3gp", "3g2", "ogv"]
  public static let docExt: Set<String> = ["pdf", "icns"]

  /// Whether a preview is drawn for a file of this extension, lower case.
  public static func canPreview(_ ext: String) -> Bool {
    rasterExt.contains(ext) || docExt.contains(ext) || videoExt.contains(ext)
  }

  // MARK: Ingest

  /// A raw image or file entry turned into its stored form, with its size stamped. An image needs
  /// its bytes, in any format ImageIO reads, and is kept as png. Text and url pass through.
  public func ingest(_ entry: CBEntry, image: Data? = nil, now: Int) async -> CBEntry {
    var e = entry
    if e.kind == "image", let image {
      ensure(dataDir)
      ensure(thumbDir)
      let id = newId(now: now) { id in
        [dataDir.appendingPathComponent("img-\(id).png"), dataDir.appendingPathComponent("prev-\(id).png"),
         thumbDir.appendingPathComponent("thumb-\(id).png")]
      }
      let full = dataDir.appendingPathComponent("img-\(id).png")
      let thumb = thumbDir.appendingPathComponent("thumb-\(id).png")
      let prev = dataDir.appendingPathComponent("prev-\(id).png")
      guard Self.writePNG(data: image, to: full) else { return e }
      e.full = full.path
      e.size = Self.fileSize(full)
      e.thumb = await render(full, ext: "png", to: thumb, edge: limits.thumbEdge) ? thumb.path : nil
      e.prev = await render(full, ext: "png", to: prev, edge: limits.previewEdge) ? prev.path : nil
    } else if e.kind == "file", let paths = e.paths {
      let files = await snapshot(paths, now: now)
      e.files = files
      e.paths = nil
      e.size = files.reduce(0) { $0 + ($1.size ?? 0) }
    }
    return e
  }

  /// Each copied path as a file element: a folder linked, a file frozen when small enough, and a
  /// preview drawn for any file a preview can be drawn for, from the frozen copy when there is one.
  func snapshot(_ paths: [String], now: Int) async -> [CBFile] {
    var files: [CBFile] = []
    for p in paths {
      var el = CBFile(path: p)
      var isDir: ObjCBool = false
      if FileManager.default.fileExists(atPath: p, isDirectory: &isDir) {
        if isDir.boolValue {
          el.isDir = true
        } else {
          let size = Self.fileSize(URL(fileURLWithPath: p))
          el.size = size
          let ext = CBModel.fileExt(p)
          var source = URL(fileURLWithPath: p)
          if size == nil || size! <= limits.maxFileSnapshot {
            var base = CBModel.basename(p)
            if base.isEmpty { base = "file" + (ext.isEmpty ? "" : "." + ext) }
            ensure(filesDir)
            let id = newId(now: now) { [filesDir.appendingPathComponent($0)] }
            let dir = filesDir.appendingPathComponent(id)
            let dest = dir.appendingPathComponent(base)
            if (try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)) != nil,
              (try? FileManager.default.copyItem(at: source.resolvingSymlinksInPath(), to: dest)) != nil {
              el.stored = dest.path
              source = dest
            }
          }
          if Self.canPreview(ext) {
            let id = newId(now: now) { [filesDir.appendingPathComponent("prev-\($0).png")] }
            let prev = filesDir.appendingPathComponent("prev-\(id).png")
            if await render(source, ext: ext, to: prev, edge: limits.previewEdge) { el.prev = prev.path }
          }
        }
      }
      files.append(el)
    }
    return files
  }

  // MARK: Release and the byte budget

  /// Every file an entry holds in the store deleted, as it leaves the history.
  public func release(_ e: CBEntry) {
    if e.kind == "image" {
      for p in [e.full, e.thumb, e.prev] { remove(p) }
    } else if e.kind == "file" {
      for el in e.files ?? [] {
        dropStored(el.stored)
        remove(el.prev)
      }
    }
  }

  /// The frozen bytes an entry holds: an image's full copy, or the files actually copied.
  public static func storedBytes(_ e: CBEntry) -> Int {
    if e.kind == "image" { return e.full != nil ? (e.size ?? 0) : 0 }
    if e.kind == "file" { return (e.files ?? []).reduce(0) { $0 + ($1.stored != nil ? ($1.size ?? 0) : 0) } }
    return 0
  }

  /// The frozen bytes kept under cap, oldest first: a file's copies deleted and the file kept as a
  /// link, an image taken out of the list. Answers the images taken out, whose files the caller
  /// releases once the list is written.
  public func enforceBudget(_ history: inout [CBEntry], cap: Int) -> [CBEntry] {
    var total = history.reduce(0) { $0 + Self.storedBytes($1) }
    var removed: [CBEntry] = []
    var i = history.count - 1
    while i >= 0 && total > cap {
      let freed = Self.storedBytes(history[i])
      if freed > 0 {
        if history[i].kind == "image" {
          removed.append(history.remove(at: i))
        } else if var files = history[i].files {
          for j in files.indices where files[j].stored != nil {
            dropStored(files[j].stored)
            files[j].stored = nil
          }
          history[i].files = files
        }
        total -= freed
      }
      i -= 1
    }
    return removed
  }

  // A frozen copy, and the directory of its own it sits in. An entry frozen before that layout has
  // its copy straight under files/, and then only the file goes.
  func dropStored(_ stored: String?) {
    guard let stored else { return }
    remove(stored)
    let dir = URL(fileURLWithPath: stored).deletingLastPathComponent().standardizedFileURL
    if dir != filesDir.standardizedFileURL, inside(dir.path, filesDir.path) {
      try? FileManager.default.removeItem(at: dir)
    }
  }

  func remove(_ path: String?) {
    guard let path, inside(path, dataDir.path) else { return }
    try? FileManager.default.removeItem(atPath: path)
  }

  func inside(_ path: String, _ root: String) -> Bool {
    let p = URL(fileURLWithPath: path).standardizedFileURL.path
    return p.hasPrefix(root.hasSuffix("/") ? root : root + "/")
  }

  // MARK: Drawing previews

  /// A png at most edge pixels on its longer side drawn from source, answering whether it was
  /// written. ImageIO for a raster image or an icns, Core Graphics for a pdf's first page,
  /// AVFoundation for a video, a point a tenth to most of the way in.
  public func render(_ source: URL, ext: String, to dest: URL, edge: Int) async -> Bool {
    if Self.videoExt.contains(ext) { return await Self.videoFrame(source, to: dest, edge: edge) }
    if ext == "pdf" { return Self.pdfPage(source, to: dest, edge: edge) }
    if Self.rasterExt.contains(ext) || ext == "icns" { return Self.scaled(source, to: dest, edge: edge) }
    return false
  }

  static func scaled(_ source: URL, to dest: URL, edge: Int) -> Bool {
    guard let src = CGImageSourceCreateWithURL(source as CFURL, nil), CGImageSourceGetCount(src) > 0 else { return false }
    // An icns holds every size, so the largest is drawn from rather than the first.
    var index = CGImageSourceGetPrimaryImageIndex(src), largest = 0
    for i in 0..<CGImageSourceGetCount(src) {
      let props = CGImageSourceCopyPropertiesAtIndex(src, i, nil) as? [CFString: Any]
      let w = (props?[kCGImagePropertyPixelWidth] as? Int) ?? 0, h = (props?[kCGImagePropertyPixelHeight] as? Int) ?? 0
      if max(w, h) > largest { largest = max(w, h); index = i }
    }
    let opts: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: largest > 0 ? min(edge, largest) : edge,
    ]
    guard let img = CGImageSourceCreateThumbnailAtIndex(src, index, opts as CFDictionary) else { return false }
    return writePNG(img, to: dest)
  }

  static func pdfPage(_ source: URL, to dest: URL, edge: Int) -> Bool {
    guard let doc = CGPDFDocument(source as CFURL), let page = doc.page(at: 1) else { return false }
    let box = page.getBoxRect(.cropBox)
    guard box.width > 0, box.height > 0 else { return false }
    let scale = CGFloat(edge) / max(box.width, box.height)
    let w = max(1, Int((box.width * scale).rounded())), h = max(1, Int((box.height * scale).rounded()))
    guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { return false }
    // look-exempt, the page's own paper drawn into a stored picture, content and not Olm's look
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
    ctx.scaleBy(x: scale, y: scale)
    ctx.translateBy(x: -box.minX, y: -box.minY)
    ctx.drawPDFPage(page)
    guard let img = ctx.makeImage() else { return false }
    return writePNG(img, to: dest)
  }

  static func videoFrame(_ source: URL, to dest: URL, edge: Int) async -> Bool {
    let asset = AVURLAsset(url: source)
    let seconds = (try? await asset.load(.duration)).map(CMTimeGetSeconds) ?? 0
    let at = seconds.isFinite && seconds > 0.4 ? seconds * (0.1 + Double.random(in: 0..<0.75)) : 0
    let generator = AVAssetImageGenerator(asset: asset)
    generator.appliesPreferredTrackTransform = true
    generator.maximumSize = CGSize(width: edge, height: edge)
    guard let img = try? await generator.image(at: CMTime(seconds: at, preferredTimescale: 600)).image else { return false }
    return writePNG(img, to: dest)
  }

  // MARK: Disk

  static func writePNG(_ img: CGImage, to dest: URL) -> Bool {
    guard let out = CGImageDestinationCreateWithURL(dest as CFURL, UTType.png.identifier as CFString, 1, nil) else { return false }
    CGImageDestinationAddImage(out, img, nil)
    return CGImageDestinationFinalize(out)
  }

  /// Image bytes of any format ImageIO reads written as a png.
  static func writePNG(data: Data, to dest: URL) -> Bool {
    guard let src = CGImageSourceCreateWithData(data as CFData, nil),
      let img = CGImageSourceCreateImageAtIndex(src, CGImageSourceGetPrimaryImageIndex(src), nil) else { return false }
    return writePNG(img, to: dest)
  }

  static func fileSize(_ url: URL) -> Int? {
    (try? FileManager.default.attributesOfItem(atPath: url.resolvingSymlinksInPath().path))?[.size] as? Int
  }

  func ensure(_ dir: URL) {
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  }

  /// The Lua layer's id, the time and a number to 100000, drawn again while any path it would name
  /// is taken, where the Lua takes its chances.
  func newId(now: Int, _ paths: (String) -> [URL]) -> String {
    while true {
      let id = "\(now)-\(Int.random(in: 1...100_000))"
      if !paths(id).contains(where: { FileManager.default.fileExists(atPath: $0.path) }) { return id }
    }
  }
}
