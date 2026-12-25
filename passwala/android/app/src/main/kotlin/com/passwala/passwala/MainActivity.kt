package com.passwala.passwala

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Hands shared links to Flutter: the link that opened the app
 * (getInitialLink) and links that arrive while it is open (onLink).
 * Links: https://passwala-app-api.onrender.com/e/<id> and passwala://event/<id>.
 */
class MainActivity : FlutterActivity() {
    private var links: MethodChannel? = null
    private var initialLink: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        initialLink = linkOf(intent)
        links = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "passwala/links").apply {
            setMethodCallHandler { call, result ->
                if (call.method == "getInitialLink") {
                    result.success(initialLink)
                    initialLink = null // only once
                } else {
                    result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        linkOf(intent)?.let { links?.invokeMethod("onLink", it) }
    }

    private fun linkOf(intent: Intent?): String? =
        if (intent?.action == Intent.ACTION_VIEW) intent.dataString else null
}
