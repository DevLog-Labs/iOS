//
//  DetailPanel.swift
//  PresentationShared
//
//  Created by opfic on 11/16/26.
//

import SwiftUI
import Translation
import UIComposable

public extension View {
    // 상세 판 안에서는 이 위쪽 막대 대신 "위치 / 항목" 경로와 닫기 버튼의 판 막대 표시
    func detailPanel(location: Text, title: Text) -> some View {
        modifier(DetailPanelModifier(location: location, title: title))
    }
}

extension EnvironmentValues {
    // 사이드바까지 창 전체를 덮는 상세 판 안의 화면인지 여부
    var isInDetailPanel: Bool {
        get { self[IsInDetailPanelKey.self] }
        set { self[IsInDetailPanelKey.self] = newValue }
    }

    private struct IsInDetailPanelKey: EnvironmentKey {
        static let defaultValue = false
    }
}

// 사이드바가 있는 창에서 항목을 열면 사이드바까지 창 전체를 덮는 상세 판
// 위치와 크기는 고정하고 위쪽 막대는 내용이 detailPanel이나 DetailPanelBar로 그림
struct DetailPanelFrame<Content: View>: View {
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

private struct DetailPanelModifier: ViewModifier {
    @Environment(\.isInDetailPanel) private var isInDetailPanel
    let location: Text
    let title: Text

    func body(content: Content) -> some View {
        if isInDetailPanel {
            DetailPanelBar(location: location, title: title)
        } else {
            content
        }
    }
}

// 상세 판 위쪽 막대, "위치 / 항목" 경로와 버튼, 닫기 버튼 표시
struct DetailPanelBar<Actions: View>: View {
    @Environment(\.dismiss) private var dismiss
    private let location: Text
    private let title: Text
    private let actions: Actions

    init(
        location: Text,
        title: Text,
        @ViewBuilder actions: () -> Actions
    ) {
        self.location = location
        self.title = title
        self.actions = actions()
    }

    var body: some View {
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

extension DetailPanelBar where Actions == EmptyView {
    init(location: Text, title: Text) {
        self.init(location: location, title: title, actions: { EmptyView() })
    }
}

extension View {
    // 판 어디를 우클릭하거나 길게 눌러도 판을 제자리에 둔 채 누른 자리에 메뉴 표시
    // 본문 글자를 누르면 그 단어의 복사하기, 찾아보기, 번역을, 태그를 누르면 그 태그의 복사하기를 판 항목 위에 표시
    func detailPanelMenu(
        text: DetailPanelTextReader? = nil,
        _ menu: @escaping () -> UIMenu
    ) -> some View {
        modifier(DetailPanelMenuModifier(text: text, menu: menu))
    }
}

// 판 메뉴가 누른 자리의 본문 단어를 읽는 방법
// 누른 자리가 본문 안이면 그 자리 글자의 단어를 읽는 함수이고 본문 밖이면 nil, 읽은 단어는 글자 밖이면 nil
struct DetailPanelTextReader {
    let word: @MainActor (CGPoint, UIView) -> (() async -> String?)?
}

// 번역할 단어와 번역 창을 붙일 판 안의 자리
private struct DetailPanelTranslation {
    let text: String
    let anchor: UnitPoint
}

private struct DetailPanelMenuModifier: ViewModifier {
    @State private var translation: DetailPanelTranslation?
    let text: DetailPanelTextReader?
    let menu: () -> UIMenu

    func body(content: Content) -> some View {
        content
            .background(
                DetailPanelMenuAnchorView.composable { view in
                    view.menu = menu
                    view.text = text
                    view.translate = { translation = $0 }
                }
            )
            .translationPresentation(
                isPresented: Binding(
                    get: { translation != nil },
                    set: { isPresented in
                        if !isPresented {
                            translation = nil
                        }
                    }
                ),
                text: translation?.text ?? "",
                attachmentAnchor: .point(translation?.anchor ?? .center)
            )
    }
}

// 판 크기를 재는 뒤쪽 뷰, 메뉴는 판을 띄운 화면의 뷰에 붙여 판 위 내용을 눌러도 열림
@MainActor
private final class DetailPanelMenuAnchorView: UIView, UICoordinatedComposable {
    var menu: () -> UIMenu = { UIMenu() }
    var text: DetailPanelTextReader?
    var translate: (DetailPanelTranslation) -> Void = { _ in }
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
        coordinator.text = text
        coordinator.translate = translate
    }

    func disconnect(coordinator: DetailPanelMenuCoordinator) {
        coordinator.uninstall()
        self.coordinator = nil
    }
}

private final class DetailPanelMenuCoordinator: NSObject, UIContextMenuInteractionDelegate {
    var menu: (() -> UIMenu)?
    var text: DetailPanelTextReader?
    var translate: ((DetailPanelTranslation) -> Void)?
    private weak var anchor: UIView?
    private weak var host: UIViewController?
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
        self.host = host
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
        // 태그를 누르면 그 태그의 복사하기를 판 항목 위에 표시
        var hit = view.hitTest(location, with: nil)
        while let next = hit, !(next is TagCopyView) {
            hit = next.superview
        }
        if let tag = (hit as? TagCopyView)?.tagText {
            let copy = UIAction(
                title: String(localized: "detail_panel_text_copy", bundle: PresentationResources.bundle),
                image: UIImage(systemName: "doc.on.doc")
            ) { _ in
                UIPasteboard.general.string = tag
            }
            return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in
                UIMenu(children: [UIMenu(options: .displayInline, children: [copy])] + menu().children)
            }
        }

        guard let readWord = text?.word(location, view) else {
            return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in menu() }
        }

        // 본문 안을 누르면 단어를 읽은 뒤 판 항목 위에 단어 기능 묶음을 채움, 글자 밖이면 빈 묶음
        let words = UIDeferredMenuElement.uncached { [weak self] completion in
            Task { @MainActor in
                let word = await readWord()
                completion(word.flatMap { self?.textMenu(for: $0, at: location, in: view) }.map { [$0] } ?? [])
            }
        }
        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in
            UIMenu(children: [words] + menu().children)
        }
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

    // 웹 뷰가 글자를 길게 누를 때 띄우던 기능 중 한 단어에 쓰는 묶음
    private func textMenu(for word: String, at location: CGPoint, in view: UIView) -> UIMenu {
        let bundle = PresentationResources.bundle

        return UIMenu(options: .displayInline, children: [
            UIAction(
                title: String(localized: "detail_panel_text_copy", bundle: bundle),
                image: UIImage(systemName: "doc.on.doc")
            ) { _ in
                UIPasteboard.general.string = word
            },
            UIAction(
                title: String(localized: "detail_panel_text_look_up", bundle: bundle),
                image: UIImage(systemName: "character.book.closed")
            ) { [weak self] _ in
                self?.present(UIReferenceLibraryViewController(term: word), at: location, in: view)
            },
            UIAction(
                title: String(localized: "detail_panel_text_translate", bundle: bundle),
                image: UIImage(systemName: "translate")
            ) { [weak self] _ in
                guard let self, let anchor, !anchor.bounds.isEmpty else { return }

                let point = view.convert(location, to: anchor)
                translate?(DetailPanelTranslation(
                    text: word,
                    anchor: UnitPoint(x: point.x / anchor.bounds.width, y: point.y / anchor.bounds.height)
                ))
            }
        ])
    }

    // 누른 자리를 가리키는 팝오버로 시스템 화면 표시
    private func present(_ controller: UIViewController, at location: CGPoint, in view: UIView) {
        controller.modalPresentationStyle = .popover
        controller.popoverPresentationController?.sourceView = view
        controller.popoverPresentationController?.sourceRect = CGRect(origin: location, size: .zero)
        host?.present(controller, animated: true)
    }
}
