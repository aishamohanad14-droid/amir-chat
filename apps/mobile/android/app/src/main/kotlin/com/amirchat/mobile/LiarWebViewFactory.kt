package com.amirchat.mobile

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.webkit.JavascriptInterface
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

class LiarWebViewFactory(
    private val messenger: BinaryMessenger,
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(
        context: Context,
        viewId: Int,
        args: Any?,
    ): PlatformView {
        val parameters = args as? Map<*, *> ?: emptyMap<Any, Any>()
        val webView = WebView(context)
        val channel = MethodChannel(messenger, "com.amirchat.mobile/liar-game")
        val mainThread = Handler(Looper.getMainLooper())

        webView.settings.javaScriptEnabled = true
        webView.settings.domStorageEnabled = true
        webView.addJavascriptInterface(
            object {
                @JavascriptInterface
                fun postMessage(message: String) {
                    mainThread.post {
                        channel.invokeMethod("gameMessage", message)
                    }
                }
            },
            "FlutterGameBridge",
        )
        webView.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(
                view: WebView,
                request: WebResourceRequest,
            ): Boolean = request.url.host != "localhost"
        }

        val html = parameters["html"] as? String ?: ""
        val baseUrl = parameters["baseUrl"] as? String ?: "https://localhost/"
        webView.loadDataWithBaseURL(baseUrl, html, "text/html", "UTF-8", null)

        return object : PlatformView {
            override fun getView() = webView

            override fun dispose() {
                webView.stopLoading()
                webView.removeJavascriptInterface("FlutterGameBridge")
                webView.loadUrl("about:blank")
                webView.destroy()
            }
        }
    }
}
