import SwiftUI

// Mirage — réglages de l'extension fond d'écran.
let videosDir = URL(fileURLWithPath: "/Users/Shared/Mirage/Videos")
let configURL = URL(fileURLWithPath: "/Users/Shared/Mirage/config.json")

func currentFolder() -> URL {
    guard let data = try? Data(contentsOf: configURL),
          let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let path = obj["videoFolder"] as? String, !path.isEmpty else { return videosDir }
    return URL(fileURLWithPath: path)
}

func storedConfig() -> [String: Any] {
    (try? Data(contentsOf: configURL)).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
}

func saveConfig(_ changes: [String: Any]) {
    try? FileManager.default.createDirectory(at: configURL.deletingLastPathComponent(), withIntermediateDirectories: true)
    var obj = (try? Data(contentsOf: configURL)).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
    for (k, v) in changes { obj[k] = v }
    try? JSONSerialization.data(withJSONObject: obj).write(to: configURL)
    // Prévient l'extension si elle tourne déjà
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
        CFNotificationName("com.pr01ifik.mirage.config" as CFString), nil, nil, true)
}

struct SettingsView: View {
    @State private var folder = currentFolder()
    @State private var speed: Double = (storedConfig()["speed"] as? Double) ?? 1
    @State private var fill: Bool = (storedConfig()["fill"] as? Bool) ?? true

    var body: some View {
        Form {
            Section {
                LabeledContent("Dossier de vidéos") {
                    HStack {
                        Text(folder.abbreviatingHome)
                            .foregroundStyle(.secondary)
                            .lineLimit(1).truncationMode(.middle)
                        Button("Choisir…") { choose() }
                    }
                }
            }
            Section {
                LabeledContent("Vitesse") {
                    HStack {
                        Slider(value: $speed, in: 0.25...2, step: 0.25)
                            .frame(width: 160)
                        Text(String(format: "%g×", speed)).monospacedDigit()
                            .frame(width: 40, alignment: .trailing)
                    }
                }
                Picker("Affichage", selection: $fill) {
                    Text("Remplir l'écran").tag(true)
                    Text("Ajuster").tag(false)
                }
            }
            .onChange(of: speed) { saveConfig(["speed": speed]) }
            .onChange(of: fill) { saveConfig(["fill": fill]) }
            Section {
                Button("Ouvrir Fond d'écran…") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Wallpaper-Settings.extension")!)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460, height: 290)
        .onAppear { try? FileManager.default.createDirectory(at: videosDir, withIntermediateDirectories: true) }
    }

    func choose() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.directoryURL = folder
        if panel.runModal() == .OK, let url = panel.url {
            saveConfig(["videoFolder": url.path])
            folder = url
        }
    }
}

extension URL {
    var abbreviatingHome: String { (path as NSString).abbreviatingWithTildeInPath }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct MirageApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    var body: some Scene {
        Window("Mirage", id: "main") {
            SettingsView()
        }
        .windowResizability(.contentSize)
    }
}
