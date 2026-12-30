import SwiftUI
import UniformTypeIdentifiers

enum WorkspaceSwitcherMode: Equatable {
    case hubFilter
    case chatActive
}

func abbreviatedWorkspacePath(_ raw: String) -> String {
    if raw == "~" || raw.hasPrefix("~/") { return raw }
    let home = NSHomeDirectory()
    if raw == home { return "~" }
    if raw.hasPrefix(home + "/") {
        return "~/" + String(raw.dropFirst(home.count + 1))
    }
    let parts = raw.split(separator: "/", omittingEmptySubsequences: true)
    if parts.count >= 2, parts[0] == "Users" {
        if parts.count == 2 { return "~" }
        return "~/" + parts.dropFirst(2).joined(separator: "/")
    }
    return raw
}

struct WorkspaceSwitcherSheet: View {
    @Environment(\.grokPalette) private var p
    @ObservedObject var store: GrokBotStore
    let mode: WorkspaceSwitcherMode
    let onDismiss: () -> Void

    @StateObject private var searchQuery = LocalValue("")
    @StateObject private var showAddBar = LocalValue(false)
    @StateObject private var createNewFolderMode = LocalValue(true)
    @StateObject private var initGitRepo = LocalValue(true)
    @StateObject private var pathInput = LocalValue("")
    @StateObject private var isAdding = LocalValue(false)
    @StateObject private var showFolderImporter = LocalValue(false)
    @StateObject private var pendingDeleteWorkspace = LocalValue<PcWorkspace?>(nil)

    private var trimmedQuery: String {
        searchQuery.value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var filteredWorkspaces: [PcWorkspace] {
        let query = trimmedQuery
        guard !query.isEmpty else { return store.orderedWorkspaces }
        return store.orderedWorkspaces.filter { ws in
            ws.name.lowercased().contains(query)
                || ws.gitBranch.lowercased().contains(query)
                || ws.path.lowercased().contains(query)
                || abbreviatedWorkspacePath(ws.path).lowercased().contains(query)
        }
    }

    private var pinnedWorkspaces: [PcWorkspace] {
        let pinnedSet = Set(store.pinnedWorkspaceIds)
        return filteredWorkspaces.filter { pinnedSet.contains($0.id) }
    }

    private var remainingWorkspaces: [PcWorkspace] {
        let pinnedSet = Set(store.pinnedWorkspaceIds)
        return filteredWorkspaces.filter { !pinnedSet.contains($0.id) }
    }

    private var hostLabel: String {
        store.selectedComputer.name.replacingOccurrences(of: ".local", with: "")
    }

    private var sheetMinWidth: CGFloat? {
        #if os(macOS)
        return 500
        #else
        return nil
        #endif
    }

    private var sheetMinHeight: CGFloat? {
        #if os(macOS)
        return 560
        #else
        return nil
        #endif
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            searchField
                .padding(.horizontal, 20)
                .padding(.top, 14)
            addCustomDirectoryBar
                .padding(.horizontal, 20)
                .padding(.top, 10)
            GrokHairline()
                .padding(.top, 12)
            workspaceList
        }
        .background(
            ZStack {
                GrokAmbientBackground(accent: p.cyan, secondary: p.violet)
                p.bg.opacity(0.62)
            }
        )
        .frame(minWidth: sheetMinWidth, minHeight: sheetMinHeight)
        .fileImporter(
            isPresented: $showFolderImporter.value,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false
        ) { result in
            handleFolderImport(result)
        }
        .confirmationDialog(
            "移除自定义工作区？",
            isPresented: Binding(
                get: { pendingDeleteWorkspace.value != nil },
                set: { if !$0 { pendingDeleteWorkspace.value = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let target = pendingDeleteWorkspace.value {
                Button("移除 \(target.name)", role: .destructive) {
                    pendingDeleteWorkspace.value = nil
                    Task { @MainActor in
                        await store.removeCustomWorkspace(target.id)
                    }
                }
            }
            Button("取消", role: .cancel) {
                pendingDeleteWorkspace.value = nil
            }
        } message: {
            Text("仅从 Grok Bot 工作区列表移除，不会删除你磁盘上的真实文件夹。")
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("工作区")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(p.ink1)
                    .tracking(-0.35)
                HStack(spacing: 6) {
                    GrokStatusDot(color: store.pcOnline ? p.emerald : p.rose, size: 5.5)
                    Text("\(hostLabel) · 共 \(store.workspaces.count) 个工作区")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(p.ink3)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            Button("完成", action: onDismiss)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(p.cyan)
                .padding(.horizontal, 13)
                .padding(.vertical, 7)
                .grokGlassCapsule(fill: p.surface2)
                .buttonStyle(GrokPressStyle(scale: 0.95))
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
    }

    private var searchField: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13.5, weight: .medium))
                .foregroundColor(p.ink3)
            TextField("搜索工作区名称、分支或路径...", text: $searchQuery.value)
                .textFieldStyle(.plain)
                .font(.system(size: 13.5))
                .foregroundColor(p.ink1)
            if !searchQuery.value.isEmpty {
                Button {
                    searchQuery.value = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundColor(p.ink3)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9.5)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(p.surface1.opacity(p.isDark ? 0.78 : 0.86))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(p.hairline, lineWidth: 0.85)
                )
        )
    }

    private var addCustomDirectoryBar: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                    showAddBar.value.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "folder.badge.plus")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(p.cyan)
                    Text("新建 / 关联工作区文件夹")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(p.ink1)
                    Spacer()
                    Image(systemName: showAddBar.value ? "chevron.up" : "chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(p.ink3)
                }
                .contentShape(Rectangle())
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(p.surface1.opacity(p.isDark ? 0.56 : 0.68))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(showAddBar.value ? p.cyan.opacity(0.35) : p.hairline, lineWidth: 0.8)
                        )
                )
            }
            .buttonStyle(GrokPressStyle(scale: 0.995, opacity: 0.85))

            if showAddBar.value {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        addModeTab(title: "新建文件夹", icon: "folder.badge.plus", active: createNewFolderMode.value) {
                            createNewFolderMode.value = true
                        }
                        addModeTab(title: "关联已有目录", icon: "link", active: !createNewFolderMode.value) {
                            createNewFolderMode.value = false
                        }
                    }

                    HStack(spacing: 8) {
                        Image(systemName: createNewFolderMode.value ? "folder.badge.plus" : "folder")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(createNewFolderMode.value ? p.cyan : p.ink3)
                        TextField(
                            createNewFolderMode.value
                                ? "输入新文件夹名（如 my-app，默认建在 ~/code/）或完整路径"
                                : "~/Projects/my-app 或 /Users/...",
                            text: $pathInput.value
                        )
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5, design: .monospaced))
                        .foregroundColor(p.ink1)
                        .onSubmit { submitCustomPath() }
                        if !pathInput.value.isEmpty {
                            Button {
                                pathInput.value = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 13))
                                    .foregroundColor(p.ink3)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8.5)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(p.surface2.opacity(p.isDark ? 0.62 : 0.72))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(p.hairline, lineWidth: 0.8)
                            )
                    )

                    if createNewFolderMode.value {
                        HStack(spacing: 8) {
                            Text("初始化 Git 仓库 (git init)")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(p.ink2)
                            Spacer()
                            Toggle("", isOn: $initGitRepo.value)
                                .labelsHidden()
                                .toggleStyle(.switch)
                                .controlSize(.small)
                                .tint(p.cyan)
                        }
                        .padding(.horizontal, 2)
                    }

                    HStack(spacing: 8) {
                        Button {
                            submitCustomPath()
                        } label: {
                            HStack(spacing: 5) {
                                if isAdding.value {
                                    ProgressView()
                                        .controlSize(.mini)
                                } else {
                                    Image(systemName: createNewFolderMode.value ? "folder.badge.plus" : "plus")
                                        .font(.system(size: 10.5, weight: .bold))
                                }
                                Text(createNewFolderMode.value ? "创建并切换" : "添加")
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            .foregroundColor(p.ctaFg)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7.5)
                            .background(Capsule().fill(p.ctaBg))
                        }
                        .buttonStyle(GrokPressStyle(scale: 0.95))
                        .disabled(isAdding.value || pathInput.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .opacity(isAdding.value || pathInput.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.5 : 1)

                        #if os(macOS)
                        if !createNewFolderMode.value {
                            Button {
                                showFolderImporter.value = true
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: "folder")
                                        .font(.system(size: 11, weight: .semibold))
                                    Text("选择文件夹")
                                        .font(.system(size: 12, weight: .semibold))
                                }
                                .foregroundColor(p.ink1)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7.5)
                                .grokGlassCapsule(fill: p.surface2, border: p.hairlineStrong)
                            }
                            .buttonStyle(GrokPressStyle(scale: 0.95))
                            .disabled(isAdding.value)
                        }
                        #endif

                        Spacer(minLength: 0)
                        Text(createNewFolderMode.value ? "短名称自动建在 ~/code/" : "支持 ~ 与绝对路径")
                            .font(.system(size: 10.5))
                            .foregroundColor(p.ink3)
                            .lineLimit(1)
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private func addModeTab(title: String, icon: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 10.5, weight: .semibold))
                Text(title)
                    .font(.system(size: 11.5, weight: active ? .semibold : .medium))
            }
            .foregroundColor(active ? p.cyan : p.ink3)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6.5)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(active ? p.cyanSoft : p.surface2.opacity(0.45))
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(active ? p.cyan.opacity(0.32) : p.hairline, lineWidth: 0.75)
                    )
            )
        }
        .buttonStyle(GrokPressStyle(scale: 0.97))
    }

    private var workspaceList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if mode == .hubFilter && trimmedQuery.isEmpty {
                    allWorkspacesRow
                    GrokHairline()
                        .padding(.leading, 54)
                        .padding(.trailing, 20)
                        .padding(.top, 2)
                }

                if filteredWorkspaces.isEmpty {
                    emptySearchState
                } else {
                    if !pinnedWorkspaces.isEmpty {
                        sectionHeader(title: "已置顶", detail: "\(pinnedWorkspaces.count)", icon: "pin.fill", tint: p.ember)
                        workspaceSection(pinnedWorkspaces)
                    }
                    if !remainingWorkspaces.isEmpty {
                        sectionHeader(title: "全部工作区", detail: "\(remainingWorkspaces.count)", icon: "folder", tint: p.ink3)
                        workspaceSection(remainingWorkspaces)
                    }
                }
            }
            .padding(.top, 10)
            .padding(.bottom, 20)
        }
    }

    private var allWorkspacesRow: some View {
        let selected = store.selectedProjectFilterId == nil
        return Button {
            store.selectedProjectFilterId = nil
            onDismiss()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: selected ? "square.stack.3d.up.fill" : "square.stack.3d.up")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(selected ? p.cyan : p.ink2)
                    .frame(width: 24, alignment: .center)
                VStack(alignment: .leading, spacing: 2) {
                    Text("全部工作区")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(p.ink1)
                    Text("\(store.sessions.count) 个会话 · 共 \(store.workspaces.count) 个工作区")
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundColor(p.ink3)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(p.cyan)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 11)
            .background(selected ? p.cyan.opacity(p.isDark ? 0.10 : 0.07) : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(GrokPressStyle(scale: 0.995, opacity: 0.85))
    }

    private func sectionHeader(title: String, detail: String, icon: String, tint: Color) -> some View {
        GrokSectionHeader(title: title, detail: detail, icon: icon, tint: tint)
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 6)
    }

    private func workspaceSection(_ items: [PcWorkspace]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, ws in
                if index > 0 {
                    GrokHairline()
                        .padding(.leading, 54)
                        .padding(.trailing, 20)
                }
                workspaceRow(ws)
            }
        }
    }

    private func workspaceRow(_ ws: PcWorkspace) -> some View {
        let isPinned = store.pinnedWorkspaceIds.contains(ws.id)
        let isSelected = (mode == .chatActive)
            ? store.selectedWorkspaceId == ws.id
            : store.selectedProjectFilterId == ws.id
        let sessionCount = store.sessions.filter { $0.workspaceId == ws.id }.count
        let pathLabel = abbreviatedWorkspacePath(ws.path)

        return HStack(spacing: 10) {
            Button {
                select(ws)
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: isSelected ? "folder.fill" : "folder")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(isSelected ? p.cyan : p.ink2)
                        .frame(width: 24, alignment: .center)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 7) {
                            Text(ws.name)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(p.ink1)
                                .lineLimit(1)
                            Text(ws.gitBranch)
                                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                .foregroundColor(p.ink2)
                                .padding(.horizontal, 5.5)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(p.surface2.opacity(p.isDark ? 0.85 : 0.72)))
                                .overlay(Capsule().strokeBorder(p.hairline, lineWidth: 0.7))
                                .lineLimit(1)
                        }
                        HStack(spacing: 6) {
                            Text(pathLabel)
                                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                .foregroundColor(p.ink3)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Text("·")
                                .font(.system(size: 10.5))
                                .foregroundColor(p.ink3.opacity(0.5))
                            Text("\(sessionCount) 会话")
                                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                .foregroundColor(p.ink3)
                                .fixedSize()
                        }
                    }
                    Spacer(minLength: 4)
                    if isSelected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(p.cyan)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(GrokPressStyle(scale: 0.995, opacity: 0.82))

            HStack(spacing: 2) {
                Button {
                    store.togglePinWorkspace(ws.id)
                } label: {
                    Image(systemName: isPinned ? "pin.fill" : "pin")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(isPinned ? p.ember : p.ink3)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(GrokPressStyle(scale: 0.88))
                .accessibilityLabel(isPinned ? "取消置顶" : "置顶工作区")

                Button {
                    store.startNewChatInProject(ws.id)
                    onDismiss()
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(p.ink2)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(GrokPressStyle(scale: 0.88))
                .accessibilityLabel("在该工作区新建对话")

                if ws.isCustom == true {
                    Button {
                        pendingDeleteWorkspace.value = ws
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(p.rose.opacity(0.85))
                            .frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(GrokPressStyle(scale: 0.88))
                    .accessibilityLabel("移除自定义目录")
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isSelected ? p.cyan.opacity(p.isDark ? 0.10 : 0.06) : Color.clear)
                .padding(.horizontal, 10)
        )
    }

    private var emptySearchState: some View {
        VStack(spacing: 10) {
            Image(systemName: "folder.badge.questionmark")
                .font(.system(size: 26, weight: .medium))
                .foregroundColor(p.ink3)
            VStack(spacing: 3) {
                Text("没有匹配的工作区")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(p.ink1)
                Text("试试搜索名称、分支或路径，或添加新的本地目录")
                    .font(.system(size: 11.5))
                    .foregroundColor(p.ink3)
                    .multilineTextAlignment(.center)
            }
            if !showAddBar.value {
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        showAddBar.value = true
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "folder.badge.plus")
                            .font(.system(size: 11, weight: .semibold))
                        Text("添加自定义目录")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundColor(p.cyan)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .grokGlassCapsule(fill: p.cyanSoft, border: p.cyan.opacity(0.25))
                }
                .buttonStyle(GrokPressStyle(scale: 0.95))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 34)
        .padding(.horizontal, 20)
    }

    private func select(_ ws: PcWorkspace) {
        switch mode {
        case .chatActive:
            store.selectWorkspace(ws.id)
        case .hubFilter:
            store.selectedProjectFilterId = ws.id
            store.markWorkspaceUsed(ws.id)
            store.scheduleSave()
        }
        onDismiss()
    }

    private func submitCustomPath() {
        let raw = pathInput.value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty, !isAdding.value else { return }
        let createNew = createNewFolderMode.value
        let withGit = createNew && initGitRepo.value
        isAdding.value = true
        Task { @MainActor in
            let created = await store.addCustomWorkspace(
                path: raw,
                createIfMissing: createNew,
                initGit: withGit
            )
            isAdding.value = false
            if let ws = created {
                pathInput.value = ""
                if createNew {
                    select(ws)
                }
            }
        }
    }

    private func handleFolderImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            let folderPath = url.path
            guard !folderPath.isEmpty else {
                if accessed { url.stopAccessingSecurityScopedResource() }
                return
            }
            isAdding.value = true
            Task { @MainActor in
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                await store.addCustomWorkspace(path: folderPath)
                isAdding.value = false
            }
        case .failure(let error):
            store.showToast("选择文件夹失败：\(error.localizedDescription)")
        }
    }
}
