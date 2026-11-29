import SwiftUI

struct WalletHome: View {
    private enum Sheet: String, Identifiable {
        case add, sections, reorder, payment
        var id: Self { self }
    }

    let store: WalletStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var headerIcon = 44.0
    @State private var selection: String?
    @State private var sheet: Sheet?
    @State private var confirmReset = false
    @State private var coordinator = WalletTransitionCoordinator()
    @State private var metrics = WalletScreenMetrics()
    @State private var restingContentTop: CGFloat?
    @State private var scrollOffset = ScrollOffsetBox()
    #if DEBUG
    @State private var showInspector = false
    /// Autoplay only: a corner square that flips black/white at each scripted event, so CI can find events in the video.
    @State private var autoplayMarker: Bool?
    #endif

    private var currentSection: WalletSection {
        store.visibleSections.first { $0.id == (selection ?? store.launchSectionID) } ?? .all
    }

    /// Header, section bar and section title fade out together as the card controls fade in.
    private var chromeFade: Double { 1 - Double(min(1, max(0, coordinator.chrome))) }

    var body: some View {
        NavigationStack {
            GeometryReader { root in
                ZStack(alignment: .top) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 22) {
                            Group {
                                masthead
                                    .padding(.horizontal, 20)
                                sectionBar
                            }
                            .opacity(chromeFade)
                            .offset(y: -WalletMotion.toolbarOffset * (1 - chromeFade))
                            .allowsHitTesting(!coordinator.isEngaged)
                            inventory
                                .zIndex(1)   // cards travel over the header while it fades
                        }
                        .frame(maxWidth: 610)
                        .padding(.top, 12)
                        .padding(.bottom, 30)
                        .frame(maxWidth: .infinity)
                        .onGeometryChange(for: CGFloat.self) { proxy in
                            proxy.frame(in: .named(WalletSpace.name)).minY
                        } action: { top in
                            if restingContentTop == nil { restingContentTop = top }
                            scrollOffset.value = (restingContentTop ?? top) - top
                        }
                    }
                    // The wallet keeps its scroll position while a card is open; closing restores it exactly.
                    .scrollDisabled(coordinator.isEngaged)
                    WalletExpandedChrome(store: store, coordinator: coordinator, metrics: metrics, reduceMotion: reduceMotion)
                    #if DEBUG
                    if let marker = autoplayMarker {
                        Rectangle()
                            .fill(marker ? Color.white : Color.black)
                            .frame(width: 24, height: 24)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .ignoresSafeArea()
                            .allowsHitTesting(false)
                            .transaction { $0.animation = nil }
                    }
                    if showInspector {
                        VStack {
                            Spacer()
                            WalletAnimationInspector(tuning: coordinator.tuning, coordinator: coordinator) { showInspector = false }
                        }
                    }
                    #endif
                }
                .coordinateSpace(.named(WalletSpace.name))
                .onAppear { updateMetrics(root) }
                .onChange(of: root.size) { _, _ in updateMetrics(root) }
                .onChange(of: root.safeAreaInsets) { _, _ in updateMetrics(root) }
            }
            .background {
                ZStack {
                    Color.walletPaper
                    // The expanded card sits on black; the stack fades away over it.
                    Color.black.opacity(Double(min(1, max(0, coordinator.progress))))
                }
                .ignoresSafeArea()
            }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { QRCodeCache.shared.preload(store.state.items.map(\.code)) }
            #if DEBUG
            .task { await runAutoplayIfRequested() }
            #endif
            .onChange(of: store.state.items.map(\.id)) { _, ids in
                if let selected = coordinator.selectedID, !ids.contains(selected) { coordinator.resetImmediately() }
            }
            .sheet(item: $sheet) { sheet in
                switch sheet {
                case .add:
                    AddItemEditor(store: store) { item in
                        selection = store.visibleSections.contains { $0.id == item.kind.sectionID }
                            ? item.kind.sectionID : "all"
                    }
                case .sections:
                    SectionEditor(store: store)
                case .reorder:
                    ItemOrderEditor(store: store, section: currentSection)
                case .payment:
                    if let id = store.state.paymentCard {
                        ReaderSheet(store: store, initialItemID: id)
                    }
                }
            }
            .confirmationDialog("Restore the original demo wallet?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Reset demo data", role: .destructive) {
                    store.reset()
                    selection = nil
                }
            } message: {
                Text("This removes your local changes, including added items, sections, and demo transactions.")
            }
        }
    }

    private var masthead: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack {
                WalletMark()
                Text("OrangeTower Analytics")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.walletInk)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Menu {
                    Button("Edit sections", systemImage: "square.grid.2x2") { sheet = .sections }
                    Button("Reorder items", systemImage: "arrow.up.arrow.down") { sheet = .reorder }
                        .disabled(store.items(in: currentSection.id).count < 2)
                    Menu {
                        ForEach(WalletAppearance.allCases) { appearance in
                            Button {
                                store.setAppearance(appearance)
                            } label: {
                                if store.state.appearance == appearance {
                                    Label(appearance.rawValue.capitalized, systemImage: "checkmark")
                                } else {
                                    Text(appearance.rawValue.capitalized)
                                }
                            }
                        }
                    } label: {
                        Label("Appearance", systemImage: "circle.lefthalf.filled")
                    }
                    #if DEBUG
                    Button("Animation inspector", systemImage: "slider.horizontal.3") { showInspector = true }
                    #endif
                    Button(role: .destructive) {
                        confirmReset = true
                    } label: {
                        Label("Reset demo data", systemImage: "arrow.counterclockwise")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.headline)
                        .frame(width: headerIcon, height: headerIcon)
                        .background(Color.walletPanel, in: RoundedRectangle(cornerRadius: 9))
                        .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(Color.walletLine) }
                }
                .accessibilityLabel("Wallet settings")
            }
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text("Wallet")
                    .font(.system(.largeTitle, design: .serif, weight: .semibold))
                    .foregroundStyle(Color.walletInk)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Button { sheet = .add } label: {
                    Label("Add", systemImage: "plus")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background(Color.walletPanel, in: RoundedRectangle(cornerRadius: 9))
                        .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(Color.walletLine) }
                }
                .accessibilityLabel("Add wallet item")
            }
            WalletButton(title: "Simulate tap to pay", icon: "wave.3.right") { sheet = .payment }
                .disabled(store.state.paymentCard == nil)
            Text("Demo only · Sample cards, balances, and passes")
                .font(.footnote)
                .foregroundStyle(Color.walletMuted)
        }
    }

    private var sectionBar: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 7) {
                    ForEach(store.visibleSections) { section in
                        sectionButton(section)
                            .id(section.id)
                    }
                }
                .padding(.horizontal, 20)
            }
            .scrollIndicators(.hidden)
            .onAppear { proxy.scrollTo(currentSection.id, anchor: .center) }
            .onChange(of: currentSection.id) { _, id in
                withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) { proxy.scrollTo(id, anchor: .center) }
            }
        }
    }

    private func sectionButton(_ section: WalletSection) -> some View {
        let isSelected = section.id == currentSection.id
        return Button {
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) { selection = section.id }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: section.icon)
                if isSelected { Text(section.name).fixedSize() }
            }
            .font(.subheadline.weight(.semibold))
            .frame(minWidth: 44, minHeight: 44)
            .padding(.horizontal, isSelected ? 12 : 0)
            .foregroundStyle(isSelected ? section.color.foreground : Color.walletInk)
            .background(isSelected ? section.color.background : Color.walletPanel, in: Capsule())
            .overlay { Capsule().strokeBorder(isSelected ? Color.clear : Color.walletLine) }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(section.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var inventory: some View {
        let items = store.items(in: currentSection.id)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(currentSection.name)
                    .font(.system(.title2, design: .serif, weight: .semibold))
                    .foregroundStyle(Color.walletInk)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text(items.count == 1 ? "1 item" : "\(items.count) items")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(Color.walletMuted)
            }
            .padding(.horizontal, 20)
            .opacity(chromeFade)
            if items.isEmpty {
                WalletPanel {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("This section is empty").font(.headline)
                        Text("Assign items from their settings or choose another section.")
                            .font(.subheadline).foregroundStyle(Color.walletMuted)
                    }
                }
                .padding(.horizontal, 20)
            } else {
                WalletCardStack(items: items, store: store, coordinator: coordinator,
                                metrics: metrics, scrollOffset: scrollOffset, reduceMotion: reduceMotion)
            }
        }
    }

    #if DEBUG
    /// `-WalletAutoplay` drives a scripted run of every transition for simulator recordings in CI.
    private func runAutoplayIfRequested() async {
        guard ProcessInfo.processInfo.arguments.contains("-WalletAutoplay") else { return }
        setvbuf(stdout, nil, _IOLBF, 0)   // line-buffer so CI captures the log even if the app is killed
        func pause(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }
        func mark(_ label: String) {
            autoplayMarker = !(autoplayMarker ?? true)
            print(String(format: "AUTOPLAY_T %.3f %@", Date().timeIntervalSince1970, label))
        }
        autoplayMarker = false
        let speed = ProcessInfo.processInfo.arguments.contains("-WalletSlowMotion") ? 0.25 : 1
        coordinator.tuning.playbackSpeed = speed
        let wait = 1 / speed
        await pause(2.5)
        mark("payment-open"); coordinator.scriptedSelection = "halo"; await pause(1.4 * wait)
        mark("payment-close"); coordinator.close(reduceMotion: false); await pause(1.4 * wait)
        withAnimation(.snappy(duration: 0.25)) { selection = "passes" }; await pause(1.5)
        mark("pass-open"); coordinator.scriptedSelection = "board"; await pause(1.4 * wait)
        mark("pass-close"); coordinator.close(reduceMotion: false); await pause(1.4 * wait)
        // Interruptions: open, close mid-flight, reopen mid-close, then close normally.
        mark("interrupt"); coordinator.scriptedSelection = "coffee"; await pause(0.15 * wait)
        coordinator.close(reduceMotion: false); await pause(0.12 * wait)
        coordinator.scriptedSelection = "coffee"; await pause(1.4 * wait)
        mark("interrupt-close"); coordinator.close(reduceMotion: false); await pause(1.4 * wait)
        print("AUTOPLAY final state \(coordinator.state == .collapsed ? "collapsed" : "NOT collapsed"), progress \(coordinator.progress), drag \(coordinator.dragOffset)")
        print("AUTOPLAY done")
    }
    #endif

    private func updateMetrics(_ proxy: GeometryProxy) {
        metrics.size = proxy.size
        metrics.safeArea = proxy.safeAreaInsets
    }
}
