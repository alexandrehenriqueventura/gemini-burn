import Cocoa
import WidgetKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var pythonBackend: PythonBackend?
    private var signalSources: [DispatchSourceSignal] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupSignalHandlers()

        let backend = PythonBackend()
        self.pythonBackend = backend
        backend.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        pythonBackend?.stop()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        WidgetCenter.shared.reloadTimelines(ofKind: "com.geminiburn.mac.widget")
        return true
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            guard url.scheme == "geminiburn" else { continue }
            if url.host == "day" {
                let dateParam = url.pathComponents.dropFirst().first ?? "today"
                selectHistoryDay(dateParam)
            }
        }
    }

    private func selectHistoryDay(_ date: String) {
        let preferredPort = pythonBackend?.port ?? 5678
        let ports = [preferredPort] + Array(5678...5683).filter { $0 != preferredPort }
        sendSelectDayRequest(date: date, ports: ports, index: 0)
    }

    private func sendSelectDayRequest(date: String, ports: [Int], index: Int) {
        guard index < ports.count else {
            WidgetCenter.shared.reloadTimelines(ofKind: "com.geminiburn.mac.widget")
            return
        }
        let encoded = date.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "today"
        guard let url = URL(string: "http://127.0.0.1:\(ports[index])/api/select-day?date=\(encoded)") else {
            sendSelectDayRequest(date: date, ports: ports, index: index + 1)
            return
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 1.5
        request.cachePolicy = .reloadIgnoringLocalCacheData

        URLSession.shared.dataTask(with: request) { _, response, _ in
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                DispatchQueue.main.async {
                    WidgetCenter.shared.reloadTimelines(ofKind: "com.geminiburn.mac.widget")
                }
            } else {
                self.sendSelectDayRequest(date: date, ports: ports, index: index + 1)
            }
        }.resume()
    }

    private func setupSignalHandlers() {
        for sig in [SIGTERM, SIGINT] {
            signal(sig, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: sig, queue: .main)
            source.setEventHandler { [weak self] in
                self?.pythonBackend?.stop()
                NSApp.terminate(nil)
            }
            source.resume()
            signalSources.append(source)
        }
    }
}
