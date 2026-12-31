import UIKit
import WebKit

final class TextViewerViewController: UIViewController {
    private let url: URL
    private let text: String

    init(url: URL, title: String) {
        self.url = url
        let raw = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        text = raw.count > 400_000 ? String(raw.prefix(400_000)) + "\n…" : raw
        super.init(nibName: nil, bundle: nil)
        self.title = title
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.largeTitleDisplayMode = .never
        view.backgroundColor = Palette.background
        let tv = UITextView()
        tv.isEditable = false
        tv.font = .monospacedSystemFont(ofSize: 12.5, weight: .regular)
        tv.textColor = Palette.text
        tv.backgroundColor = Palette.background
        tv.text = text
        tv.textContainerInset = UIEdgeInsets(top: 10, left: 10, bottom: 24, right: 10)
        tv.semanticContentAttribute = .forceLeftToRight
        tv.textAlignment = .left
        view.addSubview(tv)
        tv.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            tv.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tv.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            tv.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tv.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            image: UIImage(systemName: "doc.on.doc"),
            style: .plain,
            target: self,
            action: #selector(copyAll)
        )
        navigationItem.rightBarButtonItem?.accessibilityLabel = L("copy")
    }

    @objc private func copyAll() {
        UIPasteboard.general.string = text
    }
}

final class PreviewViewController: UIViewController, WKNavigationDelegate, WKUIDelegate {
    private static let base = "https://preview.salamlang.ir/"
    private let html: String
    private var web: WKWebView?

    init(html: String) {
        self.html = html
        super.init(nibName: nil, bundle: nil)
        title = L("preview_page")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.largeTitleDisplayMode = .never
        view.backgroundColor = Palette.background
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            image: UIImage(systemName: "arrow.clockwise"),
            style: .plain,
            target: self,
            action: #selector(reload)
        )
        navigationItem.rightBarButtonItem?.accessibilityLabel = L("reload")
        reload()
    }

    @objc private func reload() {
        self.web?.removeFromSuperview()
        let web = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
        web.navigationDelegate = self
        web.uiDelegate = self
        view.addSubview(web)
        web.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            web.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            web.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            web.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
        self.web = web
        web.loadHTMLString(html, baseURL: URL(string: Self.base))
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if let name = webView.title, !name.isEmpty {
            title = name
        }
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor action: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard action.navigationType == .linkActivated, let url = action.request.url else {
            decisionHandler(.allow)
            return
        }
        if url.absoluteString.hasPrefix(Self.base) {
            decisionHandler(url.fragment == nil ? .cancel : .allow)
            return
        }
        decisionHandler(.cancel)
        if ["http", "https", "mailto", "tel"].contains(url.scheme ?? "") {
            UIApplication.shared.open(url)
        }
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping () -> Void
    ) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: L("ok"), style: .default) { _ in completionHandler() })
        present(alert, animated: true)
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (Bool) -> Void
    ) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: L("cancel"), style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: L("ok"), style: .default) { _ in completionHandler(true) })
        present(alert, animated: true)
    }
}
