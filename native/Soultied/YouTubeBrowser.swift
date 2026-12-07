import SwiftUI
import WebKit
import SoultiedCore

/*
 * Finding something to watch without copying links: YouTube's own mobile site, inside the app. Search and scroll as
 * you would anywhere; open a video and a bar comes up under it, "Put it on the TV", which puts it on both your TVs in
 * Watch (and offers it to a FaceTime call over SharePlay, SharePlay.swift). Videos don't start playing in here by
 * themselves: the TV is where you watch.
 */

struct YouTubeBrowser: View {
    /// a video picked: its address and its title
    let pick: (_ link: String, _ title: String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var page = YouTubePage()

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button {
                    dismiss()
                } label: {
                    Text("Close").font(.px(15, 700))
                }
                .buttonStyle(.px(.paper, small: true))
                if page.canGoBack {
                    Button {
                        page.back()
                    } label: {
                        Text("← Back").font(.px(15, 700))
                    }
                    .buttonStyle(.px(.paper, small: true))
                }
                Spacer(minLength: 0)
                Text("Find something to watch").font(.px(15, 700)).foregroundStyle(Color.paper).lineLimit(1)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.room)

            YouTubeWeb(page: page)
                .overlay {
                    if page.loading && page.url == nil { ProgressView().tint(Color.paper) }
                }

            bar
        }
        .background(Color.room.ignoresSafeArea())
    }

    /// under the page: the video you're on, and the button that puts it on
    @ViewBuilder
    private var bar: some View {
        if let id = page.videoId {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("THIS ONE?").font(.px(11, 700)).kerning(1.2).foregroundStyle(Color.butter)
                    Text(page.cleanTitle.isEmpty ? "This video" : page.cleanTitle)
                        .font(.px(14, 700)).foregroundStyle(Color.paper).lineLimit(2)
                }
                Spacer(minLength: 0)
                Button {
                    Haptics.success()
                    pick("https://www.youtube.com/watch?v=\(id)", page.cleanTitle)
                    dismiss()
                } label: {
                    Text("Put it on the TV").font(.px(15, 700))
                }
                .buttonStyle(.px(.sage, small: true))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Color(hex: "#2b1f1b"))
            .transition(.move(edge: .bottom).combined(with: .opacity))
        } else {
            Text("Search for something, then open it. It goes on both your TVs.")
                .font(.pxSmall).foregroundStyle(Color.paper.opacity(0.75))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color(hex: "#2b1f1b"))
        }
    }
}

/// what the page is showing (kept up to date by the web view)
@Observable
final class YouTubePage {
    var url: URL?
    var title = ""
    var loading = true
    var canGoBack = false
    @ObservationIgnored weak var web: WKWebView?

    /// the video this page is (a watch page, a Short), if it is one
    var videoId: String? { url.flatMap { YouTubeLink.id($0.absoluteString) } }
    /// "Funny cats - YouTube" → "Funny cats"
    var cleanTitle: String {
        var t = title.trimmingCharacters(in: .whitespaces)
        for end in [" - YouTube", " – YouTube"] where t.hasSuffix(end) { t.removeLast(end.count) }
        return t == "YouTube" ? "" : t
    }

    func back() { web?.goBack() }
}

private struct YouTubeWeb: UIViewRepresentable {
    let page: YouTubePage

    func makeCoordinator() -> Coordinator { Coordinator(page: page) }

    func makeUIView(context: Context) -> WKWebView {
        let c = WKWebViewConfiguration()
        c.allowsInlineMediaPlayback = true
        // (nothing plays here by itself: the TV is where you watch)
        c.mediaTypesRequiringUserActionForPlayback = .all
        c.websiteDataStore = .default()
        let w = WKWebView(frame: .zero, configuration: c)
        w.allowsBackForwardNavigationGestures = true
        w.backgroundColor = .black
        w.isOpaque = false
        w.navigationDelegate = context.coordinator
        page.web = w
        context.coordinator.watch(w)
        if let u = URL(string: "https://m.youtube.com/") { w.load(URLRequest(url: u)) }
        return w
    }

    func updateUIView(_ w: WKWebView, context: Context) {}

    static func dismantleUIView(_ w: WKWebView, coordinator: Coordinator) {
        coordinator.stop()
        w.stopLoading()
        // (and quiet, in case something was playing)
        w.evaluateJavaScript("document.querySelectorAll('video').forEach(v => v.pause())")
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        let page: YouTubePage
        private var seen: [NSKeyValueObservation] = []

        init(page: YouTubePage) { self.page = page }

        func watch(_ w: WKWebView) {
            // YouTube moves between pages without loading new ones, so follow the address itself
            seen = [
                w.observe(\.url, options: [.initial, .new]) { [weak self] w, _ in self?.sync(w) },
                w.observe(\.title, options: [.initial, .new]) { [weak self] w, _ in self?.sync(w) },
                w.observe(\.isLoading, options: [.initial, .new]) { [weak self] w, _ in self?.sync(w) },
                w.observe(\.canGoBack, options: [.initial, .new]) { [weak self] w, _ in self?.sync(w) },
            ]
        }

        func stop() { seen.removeAll() }

        private func sync(_ w: WKWebView) {
            let url = w.url, title = w.title ?? "", loading = w.isLoading, back = w.canGoBack
            DispatchQueue.main.async { [page] in
                withAnimation(.easeOut(duration: 0.2)) {
                    if page.url != url { page.url = url }
                    if page.title != title { page.title = title }
                    page.loading = loading
                    page.canGoBack = back
                }
            }
        }

        // links off YouTube (an advert, a channel's website) open in Safari rather than in here
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let u = action.request.url, let host = u.host?.lowercased() else { return decisionHandler(.allow) }
            let ours = ["youtube.com", "youtu.be", "google.com", "gstatic.com", "googlevideo.com", "ytimg.com", "doubleclick.net", "googleusercontent.com"]
            if action.targetFrame?.isMainFrame == true, !ours.contains(where: { host == $0 || host.hasSuffix("." + $0) }), ["http", "https"].contains(u.scheme ?? "") {
                UIApplication.shared.open(u)
                return decisionHandler(.cancel)
            }
            decisionHandler(.allow)
        }
    }
}
