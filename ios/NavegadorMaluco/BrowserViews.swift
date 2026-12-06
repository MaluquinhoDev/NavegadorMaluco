import SwiftUI
import WebKit

struct BrowserHomeView: View {
    @StateObject private var store = BrowserStore()
    @State private var showTabs = false
    @State private var showBookmarks = false
    @State private var showHistory = false
    @State private var showGroups = false
    @State private var showNewGroup = false
    @State private var newGroupName = ""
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
                Button { showHistory = true } label: { Image(systemName: "clock.arrow.circlepath") }
                Button { showBookmarks = true } label: { Image(systemName: "bookmarks") }
                Menu {
                    Section("Navegação") {
                        Button { store.createTab() } label: { Label("Nova aba", systemImage: "plus") }
                        Button { store.createPrivateTab() } label: { Label("Nova aba privada", systemImage: "theatermasks") }
                        Button { store.restoreClosedTab() } label: { Label("Reabrir aba fechada", systemImage: "arrow.uturn.backward") }
                            .disabled(store.closedTabs.isEmpty)
                        Button { showGroups = true } label: { Label("Janelas e grupos", systemImage: "rectangle.3.group") }
                    }
                    Section("Ferramentas") {
                        Picker("Velocidade do vídeo", selection: Binding(
                            get: { store.playbackRate }, set: { store.setPlaybackRate($0) }
                        )) {
                            ForEach([0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 2.5], id: \.self) { rate in
                                Text(String(format: "%.2g×", rate)).tag(rate)
                            }
                        }
                        Picker("Proteção de pop-ups", selection: Binding(
                            get: { store.popupModeForSelectedSite }, set: { store.setPopupModeForSelectedSite($0) }
                        )) {
                            ForEach(PopupProtectionMode.allCases) { mode in Text(mode.title).tag(mode) }
                        }
                        if store.blockedPopups > 0 {
                            Text("\(store.blockedPopups) pop-ups bloqueados nesta sessão")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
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
            .padding(.horizontal, 12).padding(.top, 8).padding(.bottom, 5)

            HStack(spacing: 6) {
                Image(systemName: store.selectedGroup?.isPrivate == true ? "theatermasks" : "folder")
                    .font(.caption)
                Text(store.selectedGroup?.name ?? "Principal")
                    .font(.caption.weight(.medium)).lineLimit(1)
                Text("·").foregroundStyle(.secondary)
                Text("\(store.visibleTabs.count) abas")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button { showGroups = true } label: {
                    Image(systemName: "chevron.down").font(.caption.weight(.bold))
                }
            }
            .padding(.horizontal, 18).padding(.bottom, 6)

            if let tab = store.selectedTab {
                BrowserWebView(tab: tab).id(tab.id)
            } else {
                ContentUnavailableView("Nova aba", systemImage: "globe")
            }

            Divider()
            HStack(spacing: 0) {
                toolButton("chevron.left", disabled: store.selectedTab?.canGoBack != true) { store.goBack() }
                toolButton("chevron.right", disabled: store.selectedTab?.canGoForward != true) { store.goForward() }
                toolButton(store.selectedTab?.isLoading == true ? "xmark" : "arrow.clockwise") {
                    if store.selectedTab?.isLoading == true { store.stopLoading() } else { store.reload() }
                }
                toolButton(store.isBookmarked(store.selectedTab) ? "bookmark.fill" : "bookmark") { store.toggleBookmark() }
                toolButton("text.alignleft") { store.openReader() }
                toolButton("line.3.horizontal.decrease.circle", active: store.focusEnabled) { store.toggleFocus() }
                toolButton("clock") { showHistory = true }
                toolButton("square.on.square", badge: store.visibleTabs.count) { showTabs = true }
            }
            .padding(.vertical, 9).background(Color(.systemBackground))
        }
        .background(Color(.systemBackground)).preferredColorScheme(.dark)
        .sheet(isPresented: $showTabs) { TabListView(store: store).presentationDetents([.medium, .large]) }
        .sheet(isPresented: $showBookmarks) { BookmarkListView(store: store).presentationDetents([.medium, .large]) }
        .sheet(isPresented: $showHistory) { HistoryListView(store: store).presentationDetents([.medium, .large]) }
        .sheet(isPresented: $showGroups) { GroupManagerView(store: store).presentationDetents([.medium, .large]) }
        .sheet(item: $store.readerDocument) { ReaderSheet(document: $0) }
        .alert("Novo grupo de abas", isPresented: $showNewGroup) {
            TextField("Nome do grupo", text: $newGroupName)
            Button("Cancelar", role: .cancel) { newGroupName = "" }
            Button("Criar") {
                store.createGroup(name: newGroupName)
                newGroupName = ""
            }
        }
        .alert("Modo de leitura", isPresented: Binding(
            get: { store.readerError != nil }, set: { if !$0 { store.readerError = nil } }
        )) {
            Button("OK") { store.readerError = nil }
        } message: { Text(store.readerError ?? "") }
    }

    private func toolButton(_ symbol: String, disabled: Bool = false, active: Bool = false,
                            badge: Int? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 18, weight: .medium))
                .foregroundStyle(active ? .cyan : .primary)
                .frame(maxWidth: .infinity).contentShape(Rectangle())
                .overlay(alignment: .topTrailing) {
                    if let badge {
                        Text("\(badge)").font(.system(size: 9, weight: .bold))
                            .padding(3).background(.cyan, in: Circle()).foregroundStyle(.black)
                            .offset(x: -4, y: -7)
                    }
                }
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
    @State private var searchText = ""

    private var filteredTabs: [BrowserTab] {
        let source = store.visibleTabs
        guard !searchText.isEmpty else { return source }
        return source.filter {
            $0.title.localizedCaseInsensitiveContains(searchText) ||
            $0.address.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(filteredTabs) { tab in
                        Button {
                            store.selectTab(tab.id)
                            dismiss()
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: tab.isPrivate ? "theatermasks" : "globe")
                                    .foregroundStyle(tab.isPrivate ? Color.purple : Color.secondary)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(tab.title).foregroundStyle(.primary).lineLimit(1)
                                    Text(tab.address.isEmpty ? "Nova aba" : tab.address)
                                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer()
                                if tab.id == store.selectedTabID {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.cyan)
                                }
                            }
                        }
                        .contextMenu {
                            Button { store.duplicateTab(tab.id) } label: { Label("Duplicar aba", systemImage: "plus.square.on.square") }
                            Button { store.closeOtherTabs(keeping: tab.id) } label: { Label("Fechar outras abas", systemImage: "xmark.circle") }
                            if store.tabGroups.count > 1 {
                                Menu("Mover para grupo") {
                                    ForEach(store.tabGroups.filter { $0.isPrivate == tab.isPrivate }) { group in
                                        Button(group.name) { store.moveTab(tab.id, to: group.id) }
                                    }
                                }
                            }
                        }
                        .swipeActions {
                            Button(role: .destructive) { store.closeTab(tab.id) } label: {
                                Label("Fechar", systemImage: "xmark")
                            }
                        }
                    }
                } header: {
                    Text("\(filteredTabs.count) abas neste grupo")
                }
            }
            .searchable(text: $searchText, prompt: "Buscar entre as abas")
            .navigationTitle("Abas")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Concluir") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { store.createTab() } label: { Label("Nova aba", systemImage: "plus") }
                        Button { store.createTab(isPrivate: store.selectedGroup?.isPrivate ?? false) } label: {
                            Label("Nova aba neste grupo", systemImage: "rectangle.badge.plus")
                        }
                        Button { store.createPrivateTab() } label: {
                            Label("Nova aba privada", systemImage: "theatermasks")
                        }
                        Button { store.restoreClosedTab() } label: { Label("Reabrir aba fechada", systemImage: "arrow.uturn.backward") }
                            .disabled(store.closedTabs.isEmpty)
                    } label: { Image(systemName: "plus") }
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

struct HistoryListView: View {
    @ObservedObject var store: BrowserStore
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    @State private var confirmClear = false

    private var filtered: [BrowserHistoryItem] {
        guard !searchText.isEmpty else { return store.history }
        return store.history.filter {
            $0.title.localizedCaseInsensitiveContains(searchText) ||
            $0.url.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(filtered) { item in
                    Button {
                        if let url = URL(string: item.url) {
                            if store.selectedTab == nil { store.createTab(url: url) }
                            else { store.selectedTab?.load(url) }
                            store.addressText = item.url
                        }
                        dismiss()
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.title).foregroundStyle(.primary).lineLimit(1)
                            Text(item.url).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            Text(item.visitedAt.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption2).foregroundStyle(.tertiary)
                        }
                    }
                    .swipeActions {
                        Button(role: .destructive) { store.removeHistoryItem(item.id) } label: {
                            Label("Excluir", systemImage: "trash")
                        }
                    }
                }
            }
            .overlay {
                if filtered.isEmpty {
                    ContentUnavailableView(searchText.isEmpty ? "Histórico vazio" : "Nenhum resultado",
                                           systemImage: "clock", description: Text("As páginas visitadas aparecem aqui."))
                }
            }
            .searchable(text: $searchText, prompt: "Pesquisar no histórico")
            .navigationTitle("Histórico")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Concluir") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Limpar", role: .destructive) { confirmClear = true }
                        .disabled(store.history.isEmpty)
                }
            }
            .confirmationDialog("Apagar todo o histórico?", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("Apagar histórico", role: .destructive) { store.clearHistory() }
                Button("Cancelar", role: .cancel) {}
            }
        }
    }
}

struct GroupManagerView: View {
    @ObservedObject var store: BrowserStore
    @Environment(\.dismiss) private var dismiss
    @State private var showNewGroup = false
    @State private var groupName = ""
    @State private var confirmClearData = false

    var body: some View {
        NavigationStack {
            List {
                Section("Janelas e grupos") {
                    ForEach(store.tabGroups) { group in
                        Button {
                            store.selectGroup(group.id)
                            dismiss()
                        } label: {
                            HStack {
                                Image(systemName: group.isPrivate ? "theatermasks" : "rectangle.3.group")
                                    .foregroundStyle(group.isPrivate ? .purple : .cyan)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(group.name).foregroundStyle(.primary)
                                    Text("\(store.tabs.filter { $0.groupID == group.id }.count) abas")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if store.selectedGroupID == group.id {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.cyan)
                                }
                            }
                        }
                        .swipeActions {
                            if store.tabGroups.count > 1 {
                                Button(role: .destructive) { store.removeGroup(group.id) } label: {
                                    Label("Fechar grupo", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
                Section {
                    Button { store.restoreClosedTab() } label: {
                        Label("Reabrir última aba fechada", systemImage: "arrow.uturn.backward")
                    }
                    .disabled(store.closedTabs.isEmpty)
                    Text("As abas privadas não são restauradas após encerrar a sessão e não entram no histórico.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Button(role: .destructive) { confirmClearData = true } label: {
                        Label("Limpar dados de navegação", systemImage: "trash")
                    }
                }
            }
            .navigationTitle("Janelas e grupos")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Concluir") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showNewGroup = true } label: { Image(systemName: "plus") }
                }
            }
            .confirmationDialog("Limpar dados de navegação?", isPresented: $confirmClearData, titleVisibility: .visible) {
                Button("Apagar histórico, cookies e dados dos sites", role: .destructive) {
                    store.clearBrowsingData()
                }
                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("Isso também remove cache, armazenamento local dos sites e a lista de abas fechadas recentemente. As abas abertas permanecem na tela.")
            }
            .alert("Criar janela ou grupo", isPresented: $showNewGroup) {
                TextField("Nome", text: $groupName)
                Button("Cancelar", role: .cancel) { groupName = "" }
                Button("Criar grupo") {
                    store.createGroup(name: groupName, isPrivate: false)
                    groupName = ""
                }
                Button("Criar grupo privado") {
                    store.createGroup(name: groupName, isPrivate: true)
                    groupName = ""
                }
            } message: {
                Text("Cada grupo mantém suas próprias abas. Grupos privados usam armazenamento temporário e não são salvos na próxima sessão.")
            }
        }
    }
}
