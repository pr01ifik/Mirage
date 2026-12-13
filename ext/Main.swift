import AVFoundation
import AppKit
import CryptoKit
import ExtensionFoundation
import WallpaperExtensionKit
import WallpaperTypes

// Mirage — extension fond d'écran (Réglages Système › Fond d'écran).
// Liste les vidéos des dossiers ci-dessous et les joue en boucle via le lecteur d'Apple.

let providerIdentifier = "com.pr01ifik.mirage.fonds"
let sharedRoot = URL(fileURLWithPath: "/Users/Shared/Mirage")
let thumbnailsDir = sharedRoot.appendingPathComponent("Thumbnails")

struct VideoSource {
    let id: String
    let title: String
    let symbol: String
    let folder: URL
}

/// Dossier de vidéos choisi dans l'app Mirage (écrit dans /Users/Shared/Mirage/config.json).
func chosenFolder() -> URL {
    let fallback = sharedRoot.appendingPathComponent("Videos")
    guard let data = try? Data(contentsOf: sharedRoot.appendingPathComponent("config.json")),
          let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let path = obj["videoFolder"] as? String, !path.isEmpty else { return fallback }
    return URL(fileURLWithPath: path)
}

func currentSources() -> [VideoSource] {
    let mine = chosenFolder()
    return [
        VideoSource(id: "mine", title: "Mirage — \(mine.lastPathComponent)", symbol: "film", folder: mine),
    ]
}

func videoFiles(in folder: URL) -> [URL] {
    let exts: Set<String> = ["mov", "mp4", "m4v"]
    let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
    return files.filter { exts.contains($0.pathExtension.lowercased()) }
        .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
}

func displayName(for url: URL) -> String {
    url.deletingPathExtension().lastPathComponent
        .replacingOccurrences(of: "_", with: " ")
        .replacingOccurrences(of: "-", with: " ")
}

/// Miniature JPEG de la première image, mise en cache dans /Users/Shared/Mirage/Thumbnails.
func thumbnail(for video: URL) async -> URL? {
    let digest = SHA256.hash(data: Data(video.path.utf8)).prefix(12).map { String(format: "%02x", $0) }.joined()
    let out = thumbnailsDir.appendingPathComponent("\(digest).jpg")
    if FileManager.default.fileExists(atPath: out.path) { return out }
    try? FileManager.default.createDirectory(at: thumbnailsDir, withIntermediateDirectories: true)
    let generator = AVAssetImageGenerator(asset: AVURLAsset(url: video))
    generator.appliesPreferredTrackTransform = true
    generator.maximumSize = CGSize(width: 640, height: 360)
    guard let (cg, _) = try? await generator.image(at: CMTime(seconds: 1, preferredTimescale: 600)) else { return nil }
    let rep = NSBitmapImageRep(cgImage: cg)
    guard let jpg = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.8]) else { return nil }
    try? jpg.write(to: out)
    return out
}

/// WallpaperThumbnail.image(url:) est construit par décodage JSON (le cas d'énumération n'est pas lié directement).
func makeThumbnail(_ url: URL) throws -> WallpaperThumbnail {
    let json = try JSONSerialization.data(withJSONObject: ["image": ["url": url.absoluteString]])
    return try JSONDecoder().decode(WallpaperThumbnail.self, from: json)
}

/// Surveille le dossier choisi (et config.json) : renvoie une valeur à chaque changement,
/// ce qui pousse la liste mise à jour vers Réglages Système.
func settingsChanges() -> AsyncStream<Set<WallpaperSettingsViewModel.ContentType>> {
    AsyncStream { continuation in
        let all: Set<WallpaperSettingsViewModel.ContentType> = [.desktop, .screenSaver]
        func signature() -> String {
            var parts = [chosenFolder().path]
            for source in currentSources() {
                for f in videoFiles(in: source.folder) {
                    let d = (try? f.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
                    parts.append("\(f.path)|\(d?.timeIntervalSince1970 ?? 0)")
                }
            }
            return parts.joined(separator: "\n")
        }
        continuation.yield(all)
        let state = SignatureBox(signature())
        let timer = DispatchSource.makeTimerSource(queue: .global(qos: .utility))
        timer.schedule(deadline: .now() + 3, repeating: 3)
        timer.setEventHandler {
            let now = signature()
            if now != state.value { state.value = now; continuation.yield(all) }
        }
        timer.resume()
        continuation.onTermination = { _ in timer.cancel() }
    }
}

final class SignatureBox: @unchecked Sendable {
    var value: String
    init(_ v: String) { value = v }
}

@main
struct MirageExtension: WallpaperExtension, WallpaperExtensionSettingsProvider {
    init() {}

    func makeWallpaper(request: WallpaperCreationRequest, host: any WallpaperHostProxy) async throws -> any Wallpaper {
        guard let file = request.descriptor.files.first else { throw CocoaError(.fileNoSuchFile) }
        return LoopingVideoWallpaper(url: file, size: request.destination.size)
    }

    var settingsViewModelUpdates: (any AsyncSequence<Set<WallpaperSettingsViewModel.ContentType>, Never>)? {
        settingsChanges()
    }

    func invokeContextMenuAction(menuItemID: ContextMenuItem.ID, groupItemID: WallpaperTypes.WallpaperSettingsItem.ID) async throws {
        // L'identifiant d'un élément est « <source>:<nom du fichier> »
        let parts = groupItemID.description.split(separator: ":", maxSplits: 1).map(String.init)
        let source = currentSources().first { $0.id == parts.first }
        let file = (source != nil && parts.count == 2) ? source!.folder.appendingPathComponent(parts[1]) : nil
        let folder = source?.folder ?? chosenFolder()
        await MainActor.run {
            switch menuItemID.description {
            case "reveal":
                if let file { NSWorkspace.shared.activateFileViewerSelecting([file]) } else { NSWorkspace.shared.open(folder) }
            case "folder":
                NSWorkspace.shared.open(folder)
            default:
                NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: "/Applications/Mirage.app"),
                                                   configuration: NSWorkspace.OpenConfiguration()) { _, _ in }
            }
        }
    }

    func settingsViewModel(for contentType: WallpaperSettingsViewModel.ContentType) async throws -> WallpaperSettingsViewModel {
        var groups: [WallpaperSettingsGroup] = []
        for source in currentSources() {
            var items: [WallpaperSettingsItem] = []
            for file in videoFiles(in: source.folder) {
                guard let thumb = await thumbnail(for: file) else { continue }
                let config = try VideoWallpaperConfiguration(videos: [Video(url: file)]).encode()
                let descriptor = WallpaperChoiceDescriptor(
                    provider: WallpaperChoiceProviderID(rawValue: providerIdentifier),
                    files: [file],
                    configuration: config)
                items.append(WallpaperSettingsItem(
                    id: WallpaperSettingsItem.ID("\(source.id):\(file.lastPathComponent)"),
                    localizedName: displayName(for: file),
                    thumbnail: try makeThumbnail(thumb),
                    descriptor: descriptor,
                    isDownloaded: true,
                    options: { [] })
                    .contextMenu { [
                        ContextMenuItem(id: ContextMenuItem.ID("reveal"), localizedTitle: String(localized: "Show in Finder"), isDestructive: false),
                        ContextMenuItem(id: ContextMenuItem.ID("folder"), localizedTitle: String(localized: "Open video folder"), isDestructive: false),
                        ContextMenuItem(id: ContextMenuItem.ID("settings"), localizedTitle: String(localized: "Mirage Settings…"), isDestructive: false),
                    ] })
            }
            if !items.isEmpty {
                groups.append(WallpaperSettingsGroup(
                    id: WallpaperSettingsGroup.ID(source.id),
                    localizedName: source.title,
                    systemImageName: source.symbol,
                    items: items))
            }
        }
        return WallpaperSettingsViewModel(groups: groups, refreshPolicy: .default)
    }
}
