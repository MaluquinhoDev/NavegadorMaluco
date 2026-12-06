import Foundation
import SwiftUI
import WebKit

struct BrowserBookmark: Codable, Identifiable {
    var id = UUID()
    var title: String
    var url: String
}
struct BrowserHistoryItem: Codable, Identifiable {
    var id = UUID()
    var title: String
    var url: String
    var visitedAt = Date()
}
struct ReaderDocument: Identifiable {
    let id = UUID()
    let html: String
}

@MainActor
final class BrowserStore: ObservableObject {
    @Published var tabs: [BrowserTab] = []
    @Published var selectedTabID: UUID?
    @Published var addressText = ""
    @Published var bookmarks: [BrowserBookmark] = []
    @Published var history: [BrowserHistoryItem] = []
    @Published var focusEnabled: Bool
    @Published var playbackRate = 1.0
    @Published var readerDocument: ReaderDocument?
    @Published var readerError: String?
    @Published var blockedPopups = 0

    var selectedTab: BrowserTab? { tabs.first(where: { $0.id == selectedTabID }) }

    init() {
        bookmarks = Self.decode([BrowserBookmark].self, key: "nm.ios.bookmarks") ?? []
        history = Self.decode([BrowserHistoryItem].self, key: "nm.ios.history") ?? []
        focusEnabled = UserDefaults.standard.bool(forKey: "nm.ios.youtubeFocus")
        playbackRate = UserDefaults.standard.double(forKey: "nm.ios.playbackRate")
        if playbackRate == 0 { playbackRate = 1 }
        createTab()
    }

    func createTab(url: URL? = nil, configuration: WKWebViewConfiguration? = nil) -> BrowserTab {
        let tab = BrowserTab(focusEnabled: focusEnabled, playbackRate: playbackRate, configuration: configuration)
        tab.onPageUpdate = { [weak self, weak tab] title, address in
            guard let self, let tab else { return }
            if self.selectedTabID == tab.id { self.addressText = address }
            guard let parsed = URL(string: address), ["https", "http"].contains(parsed.scheme ?? "") else { return }
            self.history.insert(BrowserHistoryItem(title: title, url: address), at: 0)
            self.history = Array(self.history.prefix(500))
            self.persist(self.history, key: "nm.ios.history")
        }
        tab.onOpenNewTab = { [weak self] configuration, destination, source, hasUserGesture in
            self?.openPopup(configuration: configuration, destination: destination,
                            source: source, hasUserGesture: hasUserGesture)
        }
        tab.onClosePopup = { [weak self, weak tab] in
            guard let tab else { return }
            self?.closeTab(tab.id)
        }
        tabs.append(tab); selectedTabID = tab.id
        addressText = url?.absoluteString ?? ""
        if let url { tab.load(url) }
        else if configuration != nil { tab.webView.loadHTMLString("", baseURL: nil) }
        return tab
    }

    var popupModeForSelectedSite: PopupProtectionMode {
        let host = PopupProtection.host(for: URL(string: selectedTab?.address ?? ""))
        guard let host else { return .automatic }
        let raw = UserDefaults.standard.string(forKey: "nm.ios.popupProtection.\(host)") ?? "automatic"
        return PopupProtectionMode(rawValue: raw) ?? .automatic
    }

    func setPopupModeForSelectedSite(_ mode: PopupProtectionMode) {
        guard let host = PopupProtection.host(for: URL(string: selectedTab?.address ?? "")) else { return }
        UserDefaults.standard.set(mode.rawValue, forKey: "nm.ios.popupProtection.\(host)")
    }

    private func openPopup(configuration: WKWebViewConfiguration, destination: URL?,
                           source: URL?, hasUserGesture: Bool) -> WKWebView? {
        let host = PopupProtection.host(for: source)
        let rawMode = host.flatMap {
            UserDefaults.standard.string(forKey: "nm.ios.popupProtection.\($0)")
        } ?? PopupProtectionMode.automatic.rawValue
        let mode = PopupProtectionMode(rawValue: rawMode) ?? .automatic

        guard !PopupProtection.shouldBlock(destination: destination, source: source,
                                           mode: mode, hasUserGesture: hasUserGesture) else {
            blockedPopups += 1
            return nil
        }
        return createTab(url: destination, configuration: configuration).webView
    }

    func selectTab(_ id: UUID) {
        selectedTabID = id; addressText = selectedTab?.address ?? ""
    }
    func closeTab(_ id: UUID) {
        tabs.removeAll { $0.id == id }
        if tabs.isEmpty { createTab() }
        else if selectedTabID == id {
            selectedTabID = tabs.last?.id; addressText = selectedTab?.address ?? ""
        }
    }
    func navigate(_ rawValue: String) {
        let value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, let tab = selectedTab else { return }
        let candidate = value.contains(" ") ? nil : URL(string: value)
        let destination: URL
        if let candidate, let scheme = candidate.scheme?.lowercased(), ["http", "https"].contains(scheme) {
            destination = candidate
        } else if !value.contains(" "), value.contains("."), let url = URL(string: "https://" + value) {
            destination = url
        } else {
            let query = value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? value
            guard let url = URL(string: "https://duckduckgo.com/?q=" + query) else { return }
            destination = url
        }
        addressText = destination.absoluteString; tab.load(destination)
    }
    func goBack() { selectedTab?.webView.goBack() }
    func goForward() { selectedTab?.webView.goForward() }
    func reload() { selectedTab?.webView.reload() }

    func toggleBookmark() {
        guard let tab = selectedTab, !tab.address.isEmpty else { return }
        if let index = bookmarks.firstIndex(where: { $0.url == tab.address }) { bookmarks.remove(at: index) }
        else { bookmarks.insert(BrowserBookmark(title: tab.title, url: tab.address), at: 0) }
        persist(bookmarks, key: "nm.ios.bookmarks")
    }
    func isBookmarked(_ tab: BrowserTab?) -> Bool {
        guard let url = tab?.address else { return false }
        return bookmarks.contains(where: { $0.url == url })
    }
    func toggleFocus() {
        focusEnabled.toggle()
        UserDefaults.standard.set(focusEnabled, forKey: "nm.ios.youtubeFocus")
        tabs.forEach { $0.setFocusEnabled(focusEnabled) }
    }
    func setPlaybackRate(_ rate: Double) {
        playbackRate = rate
        UserDefaults.standard.set(rate, forKey: "nm.ios.playbackRate")
        tabs.forEach { $0.setPlaybackRate(rate) }
    }
    func openReader() {
        guard let tab = selectedTab,
              let readabilityURL = Bundle.main.url(forResource: "Readability", withExtension: "js"),
              let purifierURL = Bundle.main.url(forResource: "DOMPurify.min", withExtension: "js"),
              let readability = try? String(contentsOf: readabilityURL, encoding: .utf8),
              let purifier = try? String(contentsOf: purifierURL, encoding: .utf8) else {
            readerError = "Os componentes do modo leitura não foram encontrados."; return
        }
        tab.extractReader(readability: readability, purifier: purifier) { [weak self] html, error in
            Task { @MainActor in
                if let html { self?.readerDocument = ReaderDocument(html: html) }
                else { self?.readerError = error ?? "Não foi possível abrir o modo leitura." }
            }
        }
    }
    private func persist<T: Encodable>(_ value: T, key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }
    private static func decode<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}
