//
//  MarkdownRendererTextLookup.swift
//  MarkdownRenderer
//
//  Created by opfic on 11/29/26.
//

import UIKit
import WebKit

// 바깥 메뉴가 누른 자리의 렌더러 본문 단어를 읽는 방법
// 누른 자리의 뷰에서 위로 올라가며 바깥 메뉴를 쓰는 렌더러 웹 뷰를 찾음
@MainActor
public enum MarkdownRendererTextLookup {
    // 누른 자리가 바깥 메뉴를 쓰는 렌더러 본문 안이면 그 자리 글자의 단어를 읽는 함수, 본문 밖이면 nil
    // 메뉴가 뜬 뒤에는 메뉴가 누른 자리를 덮으므로 웹 뷰는 누를 때 찾아 둠
    public static func wordReader(at point: CGPoint, in view: UIView) -> (() async -> String?)? {
        guard let webView = webView(at: point, in: view) else { return nil }

        let location = view.convert(point, to: webView)
        return {
            let result = try? await webView.callAsyncJavaScript(
                wordScript,
                arguments: ["x": Double(location.x), "y": Double(location.y)],
                contentWorld: .page
            )
            return result as? String
        }
    }

    private static func webView(at point: CGPoint, in view: UIView) -> MarkdownRendererWebView? {
        var current = view.hitTest(point, with: nil)
        while let next = current, !(next is MarkdownRendererWebView) {
            current = next.superview
        }
        guard let webView = current as? MarkdownRendererWebView, webView.usesExternalMenu else { return nil }

        return webView
    }

    // 누른 자리의 글자 위치를 단어 범위로 넓히고, 단어 영역 밖이면 null
    private static let wordScript = """
        const range = document.caretRangeFromPoint(x, y);
        if (!range) { return null; }
        range.expand("word");
        const rect = range.getBoundingClientRect();
        if (x < rect.left || rect.right < x || y < rect.top || rect.bottom < y) { return null; }
        const text = range.toString().trim();
        return text.length === 0 ? null : text;
        """
}

// 누른 자리에서 렌더러 본문을 찾을 수 있도록 구분한 웹 뷰
final class MarkdownRendererWebView: WKWebView {
    // 바깥 메뉴가 누른 자리의 단어를 읽는지 여부
    var usesExternalMenu = false
}
