//
//  DetailPanel.swift
//  PresentationShared
//
//  Created by opfic on 11/16/26.
//

import SwiftUI
import UIComposable

public extension EnvironmentValues {
    // 사이드바까지 창 전체를 덮는 상세 판 안의 화면인지 여부
    var isInDetailPanel: Bool {
        get { self[IsInDetailPanelKey.self] }
        set { self[IsInDetailPanelKey.self] = newValue }
    }

    private struct IsInDetailPanelKey: EnvironmentKey {
        static let defaultValue = false
    }
}

public extension View {
    // 사이드바가 있는 창에서 항목을 열면 사이드바까지 창 전체를 덮는 상세 판
    // 위치와 크기는 고정하고 위쪽 막대는 내용이 DetailPanelBar로 그림
    func detailPanel<Item: Identifiable, Content: View>(
        item: Binding<Item?>,
        @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        modifier(
            ProminentPresentation(item: item) { item, isShown, dismiss in
                DetailPanelFrame(isShown: isShown, dismiss: dismiss) {
                    content(item)
                }
            }
        )
    }
}

private struct DetailPanelFrame<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let isShown: Bool
    let dismiss: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        ZStack {
            if isShown {
                Color.dimming
                    .ignoresSafeArea()
                    .contentShape(.rect)
                    .onTapGesture(perform: dismiss)
                    .transition(.opacity)

                content
                    .environment(\.isInDetailPanel, true)
                    // 판 안 제목 줄은 창 사이드바를 펴거나 세부 정보 사이드바를 여는 버튼 없이 표시
                    .environment(\.expandSideBar, nil)
                    .environment(\.showDetailSideBar, nil)
                    .environment(\.windowControlsInset, 0)
                    .environment(\.showsPaneTitleBar, false)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.background)
                    .clipShape(.rect(cornerRadius: CornerRadius.dialog))
                    .overlay {
                        RoundedRectangle(cornerRadius: CornerRadius.dialog)
                            .strokeBorder(Color.separator)
                    }
                    .shadow(
                        color: Color.black.opacity(colorScheme == .dark ? 0.55 : 0.3),
                        radius: 36 * AdaptiveSize.boardScale,
                        y: 24 * AdaptiveSize.boardScale
                    )
                    // 창 가장자리에서 띄운 판 위치, 디자인 캔버스 값
                    .padding(.horizontal, 48 * AdaptiveSize.boardScale)
                    .padding(.vertical, 28 * AdaptiveSize.boardScale)
                    .transition(.scale(scale: 0.98).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// 상세 판 위쪽 막대, "위치 / 항목" 경로와 버튼, 닫기 버튼 표시
public struct DetailPanelBar<Actions: View>: View {
    @Environment(\.dismiss) private var dismiss
    private let location: Text
    private let title: Text
    private let actions: Actions

    public init(
        location: Text,
        title: Text,
        @ViewBuilder actions: () -> Actions
    ) {
        self.location = location
        self.title = title
        self.actions = actions()
    }

    public var body: some View {
        PaneTitleBar {
            HStack(spacing: 8) {
                location
                    .fontWeight(.medium)
                    .foregroundStyle(Color.secondaryLabel)
                Text(verbatim: "/")
                    .fontWeight(.regular)
                    .foregroundStyle(Color.secondaryLabel)
                title
            }
        } actions: {
            actions
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
            }
            .topBarButtonStyle()
        }
    }
}

public extension DetailPanelBar where Actions == EmptyView {
    init(location: Text, title: Text) {
        self.init(location: location, title: title, actions: { EmptyView() })
    }
}

extension View {
    // 판 어디를 우클릭하거나 길게 눌러도 판을 제자리에 둔 채 누른 자리에 메뉴 표시
    func detailPanelMenu(_ menu: @escaping () -> UIMenu) -> some View {
        background(
            DetailPanelMenuAnchorView.composable { view in
                view.menu = menu
            }
        )
    }
}

// 판 크기를 재는 뒤쪽 뷰, 메뉴는 판을 띄운 화면의 뷰에 붙여 판 위 내용을 눌러도 열림
@MainActor
private final class DetailPanelMenuAnchorView: UIView, UICoordinatedComposable {
    var menu: () -> UIMenu = { UIMenu() }
    private weak var coordinator: DetailPanelMenuCoordinator?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            coordinator?.uninstall()
        } else {
            coordinator?.install(anchor: self)
        }
    }

    func makeCoordinator() -> DetailPanelMenuCoordinator {
        DetailPanelMenuCoordinator()
    }

    func connect(coordinator: DetailPanelMenuCoordinator) {
        self.coordinator = coordinator
    }

    func update(coordinator: DetailPanelMenuCoordinator) {
        coordinator.menu = menu
    }

    func disconnect(coordinator: DetailPanelMenuCoordinator) {
        coordinator.uninstall()
        self.coordinator = nil
    }
}

private final class DetailPanelMenuCoordinator: NSObject, UIContextMenuInteractionDelegate {
    var menu: (() -> UIMenu)?
    private weak var anchor: UIView?
    private var interaction: UIContextMenuInteraction?
    private var location = CGPoint.zero

    func install(anchor: UIView) {
        uninstall()
        // 판을 띄운 화면, 판 위에 다시 띄운 시트는 이 화면의 뷰 밖이라 메뉴가 열리지 않음
        var responder = anchor.next
        while let next = responder, !(next is UIViewController) {
            responder = next.next
        }
        guard let host = responder as? UIViewController else { return }

        let interaction = UIContextMenuInteraction(delegate: self)
        host.view.addInteraction(interaction)
        self.anchor = anchor
        self.interaction = interaction
    }

    func uninstall() {
        if let interaction {
            interaction.view?.removeInteraction(interaction)
        }
        interaction = nil
    }

    func contextMenuInteraction(
        _ interaction: UIContextMenuInteraction,
        configurationForMenuAtLocation location: CGPoint
    ) -> UIContextMenuConfiguration? {
        // 판 바깥 어두운 바탕에서는 열지 않음
        guard let anchor, let view = interaction.view,
              anchor.bounds.contains(view.convert(location, to: anchor)),
              let menu else { return nil }

        self.location = location
        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in menu() }
    }

    // 판을 띄워 올리지 않고 누른 자리에 메뉴를 붙이는 보이지 않는 미리보기
    func contextMenuInteraction(
        _ interaction: UIContextMenuInteraction,
        configuration: UIContextMenuConfiguration,
        highlightPreviewForItemWithIdentifier identifier: any NSCopying
    ) -> UITargetedPreview? {
        targetedPreview(in: interaction.view)
    }

    func contextMenuInteraction(
        _ interaction: UIContextMenuInteraction,
        configuration: UIContextMenuConfiguration,
        dismissalPreviewForItemWithIdentifier identifier: any NSCopying
    ) -> UITargetedPreview? {
        targetedPreview(in: interaction.view)
    }

    private func targetedPreview(in view: UIView?) -> UITargetedPreview? {
        guard let view else { return nil }

        let parameters = UIPreviewParameters()
        parameters.backgroundColor = .clear
        parameters.shadowPath = UIBezierPath()
        return UITargetedPreview(
            view: UIView(frame: CGRect(x: 0, y: 0, width: 1, height: 1)),
            parameters: parameters,
            target: UIPreviewTarget(container: view, center: location)
        )
    }
}
