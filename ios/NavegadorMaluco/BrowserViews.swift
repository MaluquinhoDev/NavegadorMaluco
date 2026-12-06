import SwiftUI
import WebKit
import UIKit

struct BrowserHomeView: View {
    @StateObject private var store = BrowserStore()
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var showTabs = false
    @State private var showBookmarks = false
    @State private var showHistory = false
    @State private var showGroups = false
    @State private var showFind = false
    @State private var findText = ""
    @FocusState private var addressFocused: Bool

    private var compactHeight: Bool { verticalSizeClass == .compact }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Pesquisar ou digitar endereço", text: $store.addressText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .submitLabel(.go)
                        .focused($addressFocused)
                        .onSubmit { navigateAddress() }
                        .accessibilityLabel("Endereço ou pesquisa")
                }
                .padding(.horizontal, 12)
                .frame(minHeight: 46)
                .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))

                Button(action: navigateAddress) {
                    Image(systemName: "arrow.right").font(.system(size: 17, weight: .semibold))
                        .frame(width: 44, height: 46)
                }
                .accessibilityLabel("Ir para endereço")

                Menu {
                    Section("Navegação") {
                        Button { store.createTab() } label: { Label("Nova aba", systemImage: "plus") }
                        Button { store.createPrivateTab() } label: { Label("Nova aba privada", systemImage: "theatermasks") }
                        Button { showTabs = true } label: { Label("Todas as abas", systemImage: "square.on.square") }
                        Button { showGroups = true } label: { Label("Janelas e grupos", systemImage: "rectangle.3.group") }
                        Button { showHistory = true } label: { Label("Histórico", systemImage: "clock") }
                        Button { showBookmarks = true } label: { Label("Favoritos", systemImage: "bookmarks") }
                        Button { store.restoreClosedTab() } label: { Label("Reabrir aba fechada", systemImage: "arrow.uturn.backward") }
                            .disabled(store.closedTabs.isEmpty)
                    }
                    Section("Ferramentas da página") {
                        Button { showFind = true } label: { Label("Buscar nesta página", systemImage: "text.magnifyingglass") }
                        Button { store.openReader() } label: { Label("Modo de leitura", systemImage: "text.alignleft") }
                        Button { store.setDesktopSite(!store.desktopSiteEnabled) } label: {
                            Label(store.desktopSiteEnabled ? "Versão para celular" : "Solicitar site para computador",
                                  systemImage: "desktopcomputer")
                        }
                        Picker("Zoom da página", selection: Binding(
                            get: { store.pageZoom }, set: { store.setPageZoom($0) }
                        )) {
                            ForEach([0.75, 0.9, 1.0, 1.1, 1.25, 1.5, 1.75], id: \.self) { zoom in
                                Text("\(Int(zoom * 100))%").tag(zoom)
                            }
                        }
                        Button { store.exportCurrentPageAsPDF() } label: { Label("Salvar página em PDF", systemImage: "doc.richtext") }
                        Button { store.shareCurrentPage() } label: { Label("Compartilhar página", systemImage: "square.and.arrow.up") }
                    }
                    Section("Mídia e proteção") {
                        Picker("Velocidade de vídeo", selection: Binding(
                            get: { store.playbackRate }, set: { store.setPlaybackRate($0) }
                        )) {
                            ForEach([0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 2.5], id: \.self) { rate in
                                Text(String(format: "%.2g×", rate)).tag(rate)
                            }
                        }
                        Button { store.toggleFocus() } label: {
                            Label(store.focusEnabled ? "Desativar foco no YouTube" : "Ativar foco no YouTube",
                                  systemImage: "line.3.horizontal.decrease.circle")
                        }
                        Picker("Proteção de pop-ups", selection: Binding(
                            get: { store.popupModeForSelectedSite }, set: { store.setPopupModeForSelectedSite($0) }
                        )) {
                            ForEach(PopupProtectionMode.allCases) { mode in Text(mode.title).tag(mode) }
                        }
                        if store.blockedPopups > 0 {
                            Label("\(store.blockedPopups) pop-ups bloqueados", systemImage: "shield.lefthalf.filled")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis").font(.system(size: 18, weight: .bold))
                        .frame(width: 44, height: 46)
                        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
                }
                .accessibilityLabel("Mais ferramentas")
            }
            .frame(maxWidth: horizontalSizeClass == .regular ? 900 : .infinity)
            .padding(.horizontal, 12)
            .padding(.top, compactHeight ? 3 : 8)
            .padding(.bottom, 5)

            HStack(spacing: 7) {
                Image(systemName: store.selectedGroup?.isPrivate == true ? "theatermasks" : "folder")
                    .foregroundStyle(store.selectedGroup?.isPrivate == true ? Color.purple : Color.secondary)
                Text(store.selectedGroup?.name ?? "Principal")
                    .font(.caption.weight(.semibold)).lineLimit(1)
                Text("·").foregroundStyle(.secondary)
                Text("\(store.visibleTabs.count) abas").font(.caption).foregroundStyle(.secondary)
                Spacer(minLength: 4)
                if store.selectedTab?.isDesktopSite == true {
                    Label("Desktop", systemImage: "desktopcomputer").font(.caption2).foregroundStyle(.secondary)
                }
                Button { showGroups = true } label: {
                    Image(systemName: "chevron.down").font(.caption.weight(.bold))
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel("Selecionar grupo de abas")
            }
            .frame(maxWidth: horizontalSizeClass == .regular ? 900 : .infinity)
            .padding(.horizontal, 16)
            .frame(minHeight: 42)

            if let tab = store.selectedTab {
                BrowserWebView(tab: tab).id(tab.id)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ContentUnavailableView("Nova aba", systemImage: "globe")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            Divider()
            HStack(spacing: 4) {
                toolButton("chevron.left", title: "Voltar", disabled: store.selectedTab?.canGoBack != true) { store.goBack() }
                toolButton("chevron.right", title: "Avançar", disabled: store.selectedTab?.canGoForward != true) { store.goForward() }
                toolButton(store.selectedTab?.isLoading == true ? "xmark" : "arrow.clockwise",
                           title: store.selectedTab?.isLoading == true ? "Parar" : "Recarregar") {
                    if store.selectedTab?.isLoading == true { store.stopLoading() } else { store.reload() }
                }
                toolButton(store.isBookmarked(store.selectedTab) ? "bookmark.fill" : "bookmark",
                           title: "Favorito", active: store.isBookmarked(store.selectedTab)) { store.toggleBookmark() }
                toolButton("square.on.square", title: "Abas", badge: store.visibleTabs.count) { showTabs = true }
            }
            .frame(maxWidth: horizontalSizeClass == .regular ? 700 : .infinity)
            .padding(.horizontal, 8)
            .padding(.top, 4)
            .padding(.bottom, compactHeight ? 2 : 5)
            .background(Color(uiColor: .secondarySystemBackground))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemBackground).ignoresSafeArea())
        .sheet(isPresented: $showTabs) { TabListView(store: store).presentationDetents([.medium, .large]).presentationDragIndicator(.visible) }
        .sheet(isPresented: $showBookmarks) { BookmarkListView(store: store).presentationDetents([.medium, .large]).presentationDragIndicator(.visible) }
        .sheet(isPresented: $showHistory) { HistoryListView(store: store).presentationDetents([.medium, .large]).presentationDragIndicator(.visible) }
        .sheet(isPresented: $showGroups) { GroupManagerView(store: store).presentationDetents([.medium, .large]).presentationDragIndicator(.visible) }
        .sheet(isPresented: $showFind) { FindInPageSheet(store: store, query: $findText).presentationDetents([.medium]).presentationDragIndicator(.visible) }
        .sheet(isPresented: $store.showShareSheet) { ActivityShareSheet(items: store.shareItems) }
        .sheet(item: $store.readerDocument) { ReaderSheet(document: $0) }
        .alert("Modo de leitura", isPresented: Binding(
            get: { store.readerError != nil }, set: { if !$0 { store.readerError = nil } }
        )) {
            Button("OK") { store.readerError = nil }
        } message: { Text(store.readerError ?? "") }
    }

    private func navigateAddress() {
        store.navigate(store.addressText)
        addressFocused = false
    }

    private func toolButton(_ symbol: String, title: String, disabled: Bool = false,
                            active: Bool = false, badge: Int? = nil,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(active ? Color.accentColor : Color.primary)
                .frame(maxWidth: .infinity, minHeight: 48)
                .contentShape(Rectangle())
                .overlay(alignment: .topTrailing) {
                    if let badge {
                        Text("\(badge)").font(.system(size: 9, weight: .bold))
                            .padding(3).background(Color.accentColor, in: Circle()).foregroundStyle(.white)
                            .offset(x: -4, y: 1)
                    }
                }
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.35 : 1)
        .accessibilityLabel(title)
    }
}

struct FindInPageSheet: View {
    @ObservedObject var store: BrowserStore
    @Binding var query: String
    @Environment(\.dismiss) private var dismiss
    @FocusState private var fieldFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section("Pesquisar no conteúdo atual") {
                    TextField("Palavra ou expressão", text: $query)
                        .focused($fieldFocused)
                        .submitLabel(.search)
                        .onSubmit { store.findInPage(query) }
                    Button("Localizar") { store.findInPage(query) }
                        .disabled(query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    if !store.findStatus.isEmpty {
                        Text(store.findStatus).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Buscar na página")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Concluir") { dismiss() } }
            }
        }
    }
}

struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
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
