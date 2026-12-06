import SwiftUI
import WebKit

struct BrowserHomeView: View {
    @StateObject private var store = BrowserStore()
    @State private var showTabs = false
    @State private var showBookmarks = false
    @FocusState private var addressFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Pesquisar ou digitar endereço", text: $store.addressText)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .keyboardType(.URL).submitLabel(.go).focused($addressFocused)
                    .onSubmit { store.navigate(store.addressText); addressFocused = false }
                Button {
                    store.navigate(store.addressText)
                    addressFocused = false
                } label: { Image(systemName: "arrow.right.circle.fill").font(.title3) }
                Button { showBookmarks = true } label: { Image(systemName: "books.vertical") }
                Menu {
                    Picker("Velocidade do vídeo", selection: Binding(
                        get: { store.playbackRate },
                        set: { store.setPlaybackRate($0) }
                    )) {
                        ForEach([0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 2.5], id: \.self) { rate in
                            Text(String(format: "%.2g×", rate)).tag(rate)
                        }
                    }
                    Divider()
                    Picker("Proteção de pop-ups", selection: Binding(
                        get: { store.popupModeForSelectedSite },
                        set: { store.setPopupModeForSelectedSite($0) }
                    )) {
                        ForEach(PopupProtectionMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    if store.blockedPopups > 0 {
                        Text("\(store.blockedPopups) pop-ups bloqueados nesta sessão")
                    }
                } label: {
                    Image(systemName: "hand.raised")
                        .overlay(alignment: .topTrailing) {
                            if store.blockedPopups > 0 {
                                Circle().fill(.red).frame(width: 7, height: 7).offset(x: 3, y: -2)
                            }
                        }
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 11)
            .background(Color(.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 15))
            .padding(.horizontal, 12).padding(.top, 8).padding(.bottom, 6)

            if let tab = store.selectedTab {
                BrowserWebView(tab: tab).id(tab.id)
            } else {
                ContentUnavailableView("Nova aba", systemImage: "globe")
            }

            Divider()
            HStack(spacing: 0) {
                toolButton("chevron.left", disabled: store.selectedTab?.canGoBack != true) { store.goBack() }
                toolButton("chevron.right", disabled: store.selectedTab?.canGoForward != true) { store.goForward() }
                toolButton("arrow.clockwise") { store.reload() }
                toolButton(store.isBookmarked(store.selectedTab) ? "bookmark.fill" : "bookmark") { store.toggleBookmark() }
                toolButton("text.alignleft") { store.openReader() }
                toolButton("line.3.horizontal.decrease.circle", active: store.focusEnabled) { store.toggleFocus() }
                toolButton("square.on.square") { showTabs = true }
            }
            .padding(.vertical, 9).background(Color(.systemBackground))
        }
        .background(Color(.systemBackground)).preferredColorScheme(.dark)
        .sheet(isPresented: $showTabs) { TabListView(store: store).presentationDetents([.medium, .large]) }
        .sheet(isPresented: $showBookmarks) { BookmarkListView(store: store).presentationDetents([.medium, .large]) }
        .sheet(item: $store.readerDocument) { ReaderSheet(document: $0) }
        .alert("Modo de leitura", isPresented: Binding(
            get: { store.readerError != nil },
            set: { if !$0 { store.readerError = nil } }
        )) {
            Button("OK") { store.readerError = nil }
        } message: { Text(store.readerError ?? "") }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showBookmarks = true } label: { Image(systemName: "books.vertical") }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker("Velocidade do vídeo", selection: Binding(
                        get: { store.playbackRate },
                        set: { store.setPlaybackRate($0) }
                    )) {
                        ForEach([0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 2.5], id: \.self) { rate in
                            Text("\(rate, specifier: "%.2g")×").tag(rate)
                        }
                    }
                } label: { Image(systemName: "speedometer") }
            }
        }
    }

    private func toolButton(_ symbol: String, disabled: Bool = false, active: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 18, weight: .medium))
                .foregroundStyle(active ? .cyan : .primary)
                .frame(maxWidth: .infinity).contentShape(Rectangle())
        }
        .disabled(disabled).opacity(disabled ? 0.35 : 1)
    }
}

struct BrowserWebView: UIViewRepresentable {
    let tab: BrowserTab
    func makeUIView(context: Context) -> WKWebView { tab.webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

struct ReaderSheet: View {
    let document: ReaderDocument
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ReaderWebView(html: document.html).ignoresSafeArea(edges: .bottom)
                .navigationTitle("Modo de leitura").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Fechar") { dismiss() } } }
        }
    }
}
struct ReaderWebView: UIViewRepresentable {
    let html: String
    func makeUIView(context: Context) -> WKWebView {
        let view = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
        view.loadHTMLString(html, baseURL: nil)
        return view
    }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
struct TabListView: View {
    @ObservedObject var store: BrowserStore
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                ForEach(store.tabs) { tab in
                    Button {
                        store.selectTab(tab.id)
                        dismiss()
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(tab.title).foregroundStyle(.primary).lineLimit(1)
                            Text(tab.address.isEmpty ? "Nova aba" : tab.address)
                                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    .swipeActions {
                        Button(role: .destructive) { store.closeTab(tab.id) } label: {
                            Label("Fechar", systemImage: "xmark")
                        }
                    }
                }
            }
            .navigationTitle("\(store.tabs.count) abas")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Concluir") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { store.createTab(); dismiss() } label: { Image(systemName: "plus") }
                }
            }
        }
    }
}
struct BookmarkListView: View {
    @ObservedObject var store: BrowserStore
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                ForEach(store.bookmarks) { bookmark in
                    Button {
                        if let url = URL(string: bookmark.url) {
                            store.selectedTab?.load(url)
                            store.addressText = bookmark.url
                        }
                        dismiss()
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(bookmark.title).foregroundStyle(.primary)
                            Text(bookmark.url).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                }
                .onDelete { offsets in
                    store.bookmarks.remove(atOffsets: offsets)
                    if let data = try? JSONEncoder().encode(store.bookmarks) {
                        UserDefaults.standard.set(data, forKey: "nm.ios.bookmarks")
                    }
                }
            }
            .navigationTitle("Favoritos")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Fechar") { dismiss() } } }
        }
    }
}
