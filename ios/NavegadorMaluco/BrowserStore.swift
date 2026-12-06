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

struct BrowserTabGroup: Codable, Identifiable, Hashable {
    var id: UUID
    var name: String
    var isPrivate: Bool
    var createdAt: Date = Date()
}

struct ClosedBrowserTab: Codable, Identifiable {
    var id = UUID()
    var title: String
    var url: String
    var groupID: UUID
    var closedAt = Date()
}

private struct SavedBrowserTab: Codable {
    var url: String
    var title: String
    var groupID: UUID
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
    @Published var tabGroups: [BrowserTabGroup] = []
    @Published var selectedGroupID: UUID?
    @Published var closedTabs: [ClosedBrowserTab] = []
    @Published var focusEnabled: Bool
    @Published var playbackRate = 1.0
    @Published var readerDocument: ReaderDocument?
    @Published var readerError: String?
    @Published var blockedPopups = 0
    @Published var findStatus = ""
    @Published var shareItems: [Any] = []
    @Published var showShareSheet = false
    @Published var pageZoom: Double = 1.0

    private let privateWebsiteDataStore = WKWebsiteDataStore.nonPersistent()

    var selectedTab: BrowserTab? { tabs.first(where: { $0.id == selectedTabID }) }
    var visibleTabs: [BrowserTab] {
        guard let selectedGroupID else { return tabs }
        return tabs.filter { $0.groupID == selectedGroupID }
    }
    var selectedGroup: BrowserTabGroup? {
        tabGroups.first(where: { $0.id == selectedGroupID })
    }

    init() {
        bookmarks = Self.decode([BrowserBookmark].self, key: "nm.ios.bookmarks") ?? []
        history = Self.decode([BrowserHistoryItem].self, key: "nm.ios.history") ?? []
        tabGroups = (Self.decode([BrowserTabGroup].self, key: "nm.ios.tabGroups") ?? []).filter { !$0.isPrivate }
        closedTabs = Self.decode([ClosedBrowserTab].self, key: "nm.ios.closedTabs") ?? []
        focusEnabled = UserDefaults.standard.bool(forKey: "nm.ios.youtubeFocus")
        playbackRate = UserDefaults.standard.double(forKey: "nm.ios.playbackRate")
        if playbackRate == 0 { playbackRate = 1 }

        if tabGroups.isEmpty {
            tabGroups = [BrowserTabGroup(id: UUID(), name: "Principal", isPrivate: false)]
            persistGroups()
        }
        selectedGroupID = tabGroups.first(where: { !$0.isPrivate })?.id ?? tabGroups.first?.id

        let saved = Self.decode([SavedBrowserTab].self, key: "nm.ios.session") ?? []
        if saved.isEmpty {
            createTab()
        } else {
            for item in saved {
                guard let url = URL(string: item.url), let group = tabGroups.first(where: { $0.id == item.groupID && !$0.isPrivate }) else { continue }
                _ = createTab(url: url, groupID: group.id, switchTo: false)
            }
            if tabs.isEmpty { createTab() }
            if let first = tabs.first { selectTab(first.id) }
        }
    }

    @discardableResult
    func createTab(url: URL? = nil, configuration: WKWebViewConfiguration? = nil,
                   isPrivate: Bool? = nil, groupID: UUID? = nil, switchTo: Bool = true) -> BrowserTab {
        let targetGroupID = groupID ?? selectedGroupID ?? tabGroups.first!.id
        let group = tabGroups.first(where: { $0.id == targetGroupID })
        let privateMode = isPrivate ?? group?.isPrivate ?? false
        let tab = BrowserTab(focusEnabled: focusEnabled, playbackRate: playbackRate,
                             configuration: configuration,
                             websiteDataStore: privateMode ? privateWebsiteDataStore : nil,
                             isPrivate: privateMode, groupID: targetGroupID)
        tab.onPageUpdate = { [weak self, weak tab] title, address in
            guard let self, let tab else { return }
            if self.selectedTabID == tab.id { self.addressText = address }
            guard !tab.isPrivate, let parsed = URL(string: address),
                  ["https", "http"].contains(parsed.scheme ?? "") else { return }
            if let first = self.history.first, first.url == address,
               Date().timeIntervalSince(first.visitedAt) < 5 {
                self.history[0].title = title
                self.history[0].visitedAt = Date()
            } else {
                self.history.insert(BrowserHistoryItem(title: title, url: address), at: 0)
            }
            self.history = Array(self.history.prefix(1000))
            self.persist(self.history, key: "nm.ios.history")
            self.persistSession()
        }
        tab.onOpenNewTab = { [weak self, weak tab] configuration, destination, source, hasUserGesture in
            guard let self, let tab else { return nil }
            return self.openPopup(parent: tab, configuration: configuration, destination: destination,
                                  source: source, hasUserGesture: hasUserGesture)
        }
        tab.onClosePopup = { [weak self, weak tab] in
            guard let tab else { return }
            self?.closeTab(tab.id)
        }
        tabs.append(tab)
        if switchTo {
            selectedGroupID = targetGroupID
            selectedTabID = tab.id
            addressText = url?.absoluteString ?? ""
            pageZoom = Double(tab.webView.pageZoom)
        }
        if let url { tab.load(url) }
        else if configuration != nil { tab.webView.loadHTMLString("", baseURL: nil) }
        persistSession()
        return tab
    }

    func createPrivateTab() {
        if let current = selectedGroup, current.isPrivate {
            _ = createTab(isPrivate: true, groupID: current.id)
        } else if let privateGroup = tabGroups.first(where: { $0.isPrivate }) {
            selectGroup(privateGroup.id)
            _ = createTab(isPrivate: true, groupID: privateGroup.id)
        } else {
            createGroup(name: "Privado", isPrivate: true)
        }
    }

    func createGroup(name: String, isPrivate: Bool = false) {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        let group = BrowserTabGroup(id: UUID(), name: cleaned, isPrivate: isPrivate)
        tabGroups.append(group)
        persistGroups()
        selectedGroupID = group.id
        _ = createTab(isPrivate: isPrivate, groupID: group.id)
    }

    func selectGroup(_ id: UUID) {
        guard let group = tabGroups.first(where: { $0.id == id }) else { return }
        selectedGroupID = id
        if let tab = tabs.last(where: { $0.groupID == id }) {
            selectTab(tab.id)
        } else {
            _ = createTab(isPrivate: group.isPrivate, groupID: id)
        }
    }

    func renameGroup(_ id: UUID, name: String) {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, let index = tabGroups.firstIndex(where: { $0.id == id }) else { return }
        tabGroups[index].name = cleaned
        persistGroups()
    }

    func removeGroup(_ id: UUID) {
        guard tabGroups.contains(where: { $0.id == id }), tabGroups.count > 1 else { return }
        let fallback = tabGroups.first(where: { $0.id != id })!
        tabs.removeAll { $0.groupID == id }
        tabGroups.removeAll { $0.id == id }
        if selectedGroupID == id { selectedGroupID = fallback.id }
        if tabs.isEmpty || !tabs.contains(where: { $0.groupID == selectedGroupID }) {
            _ = createTab(isPrivate: fallback.isPrivate, groupID: fallback.id)
        } else if let next = tabs.last(where: { $0.groupID == selectedGroupID }) {
            selectTab(next.id)
        }
        persistGroups()
        persistSession()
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

    private func openPopup(parent: BrowserTab, configuration: WKWebViewConfiguration, destination: URL?,
                           source: URL?, hasUserGesture: Bool) -> WKWebView? {
        let host = PopupProtection.host(for: source)
        let rawMode = host.flatMap { hostName in
            UserDefaults.standard.string(forKey: "nm.ios.popupProtection.\(hostName)")
        } ?? PopupProtectionMode.automatic.rawValue
        let mode = PopupProtectionMode(rawValue: rawMode) ?? .automatic
        guard !PopupProtection.shouldBlock(destination: destination, source: source,
                                           mode: mode, hasUserGesture: hasUserGesture) else {
            blockedPopups += 1
            return nil
        }
        return createTab(url: destination, configuration: configuration,
                        isPrivate: parent.isPrivate, groupID: parent.groupID).webView
    }

    func selectTab(_ id: UUID) {
        guard let tab = tabs.first(where: { $0.id == id }) else { return }
        selectedGroupID = tab.groupID
        selectedTabID = id
        addressText = tab.address
        pageZoom = Double(tab.webView.pageZoom)
    }

    func closeTab(_ id: UUID, remember: Bool = true) {
        guard let tab = tabs.first(where: { $0.id == id }) else { return }
        if remember, !tab.isPrivate, !tab.address.isEmpty,
           let url = URL(string: tab.address), ["http", "https"].contains(url.scheme ?? "") {
            closedTabs.insert(ClosedBrowserTab(title: tab.title, url: tab.address, groupID: tab.groupID), at: 0)
            closedTabs = Array(closedTabs.prefix(30))
            persist(closedTabs, key: "nm.ios.closedTabs")
        }
        tabs.removeAll { $0.id == id }
        if tabs.isEmpty {
            let fallbackGroup = tabGroups.first(where: { !$0.isPrivate }) ?? tabGroups.first!
            selectedGroupID = fallbackGroup.id
            _ = createTab(isPrivate: fallbackGroup.isPrivate, groupID: fallbackGroup.id)
        } else if selectedTabID == id {
            if let next = tabs.last(where: { $0.groupID == selectedGroupID }) ?? tabs.last {
                selectTab(next.id)
            }
        }
        persistSession()
    }

    func closeOtherTabs(keeping id: UUID) {
        let others = tabs.filter { $0.id != id }.map(\.id)
        others.forEach { closeTab($0, remember: false) }
        selectTab(id)
    }

    func duplicateTab(_ id: UUID) {
        guard let tab = tabs.first(where: { $0.id == id }) else { return }
        let url = URL(string: tab.address)
        _ = createTab(url: url, isPrivate: tab.isPrivate, groupID: tab.groupID)
    }

    func moveTab(_ id: UUID, to groupID: UUID) {
        guard let index = tabs.firstIndex(where: { $0.id == id }),
              let group = tabGroups.first(where: { $0.id == groupID }),
              tabs[index].isPrivate == group.isPrivate else { return }
        tabs[index].groupID = groupID
        tabs = tabs
        if selectedTabID == id { selectedGroupID = groupID }
        persistSession()
    }

    func restoreClosedTab() {
        guard let closed = closedTabs.first else { return }
        closedTabs.removeFirst()
        if !tabGroups.contains(where: { $0.id == closed.groupID }) {
            tabGroups.append(BrowserTabGroup(id: closed.groupID, name: "Restauradas", isPrivate: false))
            persistGroups()
        }
        persist(closedTabs, key: "nm.ios.closedTabs")
        _ = createTab(url: URL(string: closed.url), groupID: closed.groupID)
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
        addressText = destination.absoluteString
        tab.load(destination)
    }

    func setDesktopSite(_ enabled: Bool) {
        selectedTab?.setDesktopSite(enabled)
    }

    var desktopSiteEnabled: Bool { selectedTab?.isDesktopSite ?? false }

    func setPageZoom(_ zoom: Double) {
        let clamped = min(max(zoom, 0.75), 1.75)
        pageZoom = clamped
        selectedTab?.setPageZoom(CGFloat(clamped))
    }

    func findInPage(_ query: String) {
        let cleaned = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, let tab = selectedTab else {
            findStatus = "Digite um termo para pesquisar."
            return
        }
        findStatus = "Pesquisando..."
        tab.find(cleaned) { [weak self] found in
            Task { @MainActor in
                self?.findStatus = found ? "Correspondência encontrada." : "Nenhuma correspondência encontrada."
            }
        }
    }

    func shareCurrentPage() {
        guard let tab = selectedTab, !tab.address.isEmpty else { return }
        shareItems = [URL(string: tab.address) ?? tab.address]
        showShareSheet = true
    }

    func exportCurrentPageAsPDF() {
        guard let tab = selectedTab else { return }
        tab.createPDF { [weak self, weak tab] data in
            guard let self, let tab, let data else {
                Task { @MainActor in self?.readerError = "Não foi possível gerar o PDF desta página." }
                return
            }
            let safeName = tab.title.replacingOccurrences(of: "/", with: "-")
                .replacingOccurrences(of: ":", with: "-")
            let fileURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("\(safeName.prefix(48))-\(UUID().uuidString.prefix(8)).pdf")
            do {
                try data.write(to: fileURL, options: .atomic)
                Task { @MainActor in
                    self.shareItems = [fileURL]
                    self.showShareSheet = true
                }
            } catch {
                Task { @MainActor in self.readerError = "Não foi possível salvar o PDF temporário." }
            }
        }
    }

    func goBack() { selectedTab?.webView.goBack() }
    func goForward() { selectedTab?.webView.goForward() }
    func reload() { selectedTab?.webView.reload() }
    func stopLoading() { selectedTab?.webView.stopLoading() }

    func clearBrowsingData() {
        clearHistory()
        closedTabs.removeAll()
        persist(closedTabs, key: "nm.ios.closedTabs")
        UserDefaults.standard.removeObject(forKey: "nm.ios.session")
        let dataTypes = WKWebsiteDataStore.allWebsiteDataTypes()
        let stores = [WKWebsiteDataStore.default(), privateWebsiteDataStore]
        stores.forEach { dataStore in
            dataStore.fetchDataRecords(ofTypes: dataTypes) { records in
                dataStore.removeData(ofTypes: dataTypes, for: records, completionHandler: {})
            }
        }
    }

    func clearHistory() {
        history.removeAll()
        persist(history, key: "nm.ios.history")
    }

    func removeHistoryItem(_ id: UUID) {
        history.removeAll { $0.id == id }
        persist(history, key: "nm.ios.history")
    }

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
            readerError = "Os componentes do modo leitura não foram encontrados."
            return
        }
        tab.extractReader(readability: readability, purifier: purifier) { [weak self] html, error in
            Task { @MainActor in
                if let html { self?.readerDocument = ReaderDocument(html: html) }
                else { self?.readerError = error ?? "Não foi possível abrir o modo leitura." }
            }
        }
    }

    private func persistGroups() {
        persist(tabGroups.filter { !$0.isPrivate }, key: "nm.ios.tabGroups")
    }

    private func persistSession() {
        let saved = tabs.filter { !$0.isPrivate }.compactMap { tab -> SavedBrowserTab? in
            guard let url = URL(string: tab.address), ["http", "https"].contains(url.scheme ?? "") else { return nil }
            return SavedBrowserTab(url: tab.address, title: tab.title, groupID: tab.groupID)
        }
        persist(saved, key: "nm.ios.session")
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
