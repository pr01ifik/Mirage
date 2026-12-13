import AVFoundation
import AppKit
import QuartzCore
import WallpaperExtensionKit
import os

private let log = Logger(subsystem: "com.pr01ifik.mirage", category: "player")

/// Lecteur de fond d'écran : joue une vidéo en boucle en continu (bureau et écran verrouillé),
/// sans la mise en pause automatique du lecteur d'Apple.
struct MirageSettings: Equatable {
    var speed: Double = 1
    var fill: Bool = true
    static func load() -> MirageSettings {
        var r = MirageSettings()
        if let d = try? Data(contentsOf: URL(fileURLWithPath: "/Users/Shared/Mirage/config.json")),
           let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
            if let v = o["speed"] as? Double { r.speed = min(max(v, 0.1), 4) }
            if let v = o["fill"] as? Bool { r.fill = v }
        }
        return r
    }
}

final class LoopingVideoWallpaper: Wallpaper, @unchecked Sendable {
    private let root = CALayer()
    private let playerLayer: AVPlayerLayer
    private let player = AVPlayer()
    private var endObserver: NSObjectProtocol?
    private let url: URL

    private var settings = MirageSettings.load()
    private var timer: DispatchSourceTimer?

    var layer: CALayer { root }

    private func apply() {
        playerLayer.videoGravity = settings.fill ? .resizeAspectFill : .resizeAspect
        player.defaultRate = Float(settings.speed)
        if player.rate != 0 { player.rate = Float(settings.speed) }
    }

    init(url: URL, size: CGSize) {
        self.url = url
        playerLayer = AVPlayerLayer(player: player)
        root.backgroundColor = CGColor(gray: 0, alpha: 1)
        root.bounds = CGRect(origin: .zero, size: size)
        root.anchorPoint = .zero
        playerLayer.videoGravity = .resizeAspectFill
        playerLayer.frame = root.bounds
        root.addSublayer(playerLayer)

        player.isMuted = true
        player.preventsDisplaySleepDuringVideoPlayback = false
        // Un seul élément en lecture, résolution plafonnée à celle de l'écran : mémoire minimale.
        let item = AVPlayerItem(url: url)
        let px = CGSize(width: size.width * 2, height: size.height * 2)
        item.preferredMaximumResolution = px
        item.preferredForwardBufferDuration = 1
        player.automaticallyWaitsToMinimizeStalling = false
        player.replaceCurrentItem(with: item)
        endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
            guard let self else { return }
            self.player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero)
            self.player.rate = Float(self.settings.speed)
        }
        apply()
        player.play()
        let t = DispatchSource.makeTimerSource(queue: .main)
        t.schedule(deadline: .now() + 2, repeating: 2)
        t.setEventHandler { [weak self] in
            guard let self else { return }
            let new = MirageSettings.load()
            if new != self.settings { self.settings = new; self.apply() }
        }
        t.resume()
        timer = t
        log.notice("start \(url.lastPathComponent, privacy: .public) size=\(Int(size.width))x\(Int(size.height))")
    }

    func invalidate() {
        timer?.cancel(); timer = nil
        player.pause()
        if let o = endObserver { NotificationCenter.default.removeObserver(o); endObserver = nil }
        player.replaceCurrentItem(with: nil)
        playerLayer.player = nil
    }

    func update(request: WallpaperUpdateRequest) async {
        let size = request.destination.size
        log.notice("update activity=\(request.activityState.description, privacy: .public) mode=\(request.presentationMode.description, privacy: .public) size=\(Int(size.width))x\(Int(size.height))")
        if size.width > 0, size.height > 0, root.bounds.size != size {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            root.bounds = CGRect(origin: .zero, size: size)
            playerLayer.frame = root.bounds
            CATransaction.commit()
        }
        if player.rate == 0 { player.play() }
    }

    func snapshot() async throws -> WallpaperSnapshot {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 3840, height: 2160)
        let (image, _) = try await generator.image(at: player.currentTime())
        return try WallpaperSnapshot(image: image)
    }
}
