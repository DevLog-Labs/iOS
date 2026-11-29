//
//  TodoDetailPanel.swift
//  PresentationShared
//
//  Created by opfic on 11/16/26.
//

import SwiftUI
import ComposableArchitecture

// 사이드바가 있는 창의 상세 판에 연 보기 전용 Todo
// 위쪽 막대의 버튼으로 판 안 오른쪽 세부 정보 열을 열고 닫음
// 판 메뉴의 중요 표시와 완료도 세부 정보 열과 같은 속성 상태로 바로 저장
public struct TodoDetailPanel: View {
    @Environment(\.dismiss) private var dismiss
    @State private var store: StoreOf<TodoDetailFeature>
    private let location: Text
    private let windowEvent: TodoEditorWindowEvent?
    // 목록 | 상세 두 칸을 쓰는 화면만 오른쪽 칸으로 옮기기 표시
    private let onMoveToPane: (() -> Void)?
    private let onDelete: (() -> Void)?

    // 상세 상태는 연 화면의 Feature가 갖고, 창 폭이 바뀌면 같은 상태를 다른 화면이 이어 그림
    public init(
        store: StoreOf<TodoDetailFeature>,
        location: Text,
        windowEvent: TodoEditorWindowEvent? = nil,
        onMoveToPane: (() -> Void)? = nil,
        onDelete: (() -> Void)? = nil
    ) {
        self._store = State(initialValue: store)
        self.location = location
        self.windowEvent = windowEvent
        self.onMoveToPane = onMoveToPane
        self.onDelete = onDelete
    }

    public var body: some View {
        VStack(spacing: 0) {
            DetailPanelBar(
                location: location,
                title: Text(verbatim: store.todo.map { "#\($0.number)" } ?? "")
            ) {
                Button {
                    store.send(.setDetailColumnPresented(!store.isDetailColumnPresented))
                } label: {
                    Image(systemName: "sidebar.right")
                }
                .topBarButtonStyle()
            }

            HStack(spacing: 0) {
                TodoDetailView(store: store, windowEvent: windowEvent)
                if store.isDetailColumnPresented {
                    VStack(spacing: 0) {
                        PaneTitleBar(background: .secondaryBackground) {
                            Text("todo_details", bundle: PresentationResources.bundle)
                        } actions: {
                            EmptyView()
                        }
                        // 저장 결과 전달과 다른 곳에서 고친 값 반영은 판 안 상세가 맡음
                        TodoDetailSideBarView(store: store)
                    }
                    .frame(width: 280 * AdaptiveSize.boardScale)
                    .background(Color.secondaryBackground)
                    .overlay(alignment: .leading) {
                        Rectangle()
                            .fill(Color.separator)
                            .frame(width: 1)
                    }
                }
            }
        }
        // 위쪽 막대, 본문, 세부 정보 열 어디를 우클릭하거나 길게 눌러도 판 메뉴 표시
        .detailPanelMenu(text: TodoMarkdownContentView.panelTextReader) { menu }
        // 세부 정보 열을 닫아 둔 동안에도 판 메뉴로 중요 표시와 완료를 바꾸도록 속성을 불러옴
        .onAppear { store.send(.info(.onAppear)) }
    }

    // 구분선으로 나눈 묶음마다 하나의 inline 메뉴
    private var menu: UIMenu {
        let bundle = PresentationResources.bundle
        var sections = [UIMenu]()
        if let onMoveToPane {
            sections.append(UIMenu(options: .displayInline, children: [
                UIAction(
                    title: String(localized: "detail_panel_move_to_pane", bundle: bundle),
                    image: UIImage(systemName: "sidebar.left")
                ) { _ in onMoveToPane() }
            ]))
        }
        if store.info.isEditable, let editor = store.info.editor {
            sections.append(UIMenu(options: .displayInline, children: [
                UIAction(
                    title: String(localized: editor.isPinned ? "todo_action_unpin" : "todo_action_pin", bundle: bundle),
                    image: UIImage(systemName: editor.isPinned ? "star.slash" : "star")
                ) { _ in
                    store.send(.info(.editor(.binding(.set(\.isPinned, !editor.isPinned)))))
                },
                UIAction(
                    title: String(
                        localized: editor.isCompleted ? "todo_action_uncomplete" : "todo_action_complete",
                        bundle: bundle
                    ),
                    image: UIImage(systemName: editor.isCompleted ? "arrow.uturn.backward" : "checkmark")
                ) { _ in
                    store.send(.info(.editor(.binding(.set(\.isCompleted, !editor.isCompleted)))))
                }
            ]))
        }
        if let onDelete {
            sections.append(UIMenu(options: .displayInline, children: [
                UIAction(
                    title: String(localized: "common_delete", bundle: bundle),
                    image: UIImage(systemName: "trash"),
                    attributes: .destructive
                ) { _ in onDelete() }
            ]))
        }
        sections.append(UIMenu(options: .displayInline, children: [
            UIAction(
                title: String(localized: "common_close", bundle: bundle),
                image: UIImage(systemName: "xmark")
            ) { _ in dismiss() }
        ]))
        return UIMenu(children: sections)
    }
}
