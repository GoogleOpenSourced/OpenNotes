import glob, os

manifest = "android/app/src/main/AndroidManifest.xml"
s = open(manifest, encoding="utf-8").read()
s = s.replace('android:label="opennotes"', 'android:label="OpenNotes"')

perms = """
    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.RECORD_AUDIO"/>
    <uses-permission android:name="android.permission.CAMERA"/>
    <uses-permission android:name="android.permission.USE_BIOMETRIC"/>
    <uses-permission android:name="android.permission.READ_MEDIA_IMAGES"/>
    <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32"/>
"""
if "RECORD_AUDIO" not in s:
    s = s.replace("<application", perms + "    <application", 1)
if "usesCleartextTraffic" not in s:
    s = s.replace("<application", '<application android:usesCleartextTraffic="true"', 1)
open(manifest, "w", encoding="utf-8").write(s)

kt_code = """package org.opennotes.opennotes

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.speech.RecognizerIntent
import androidx.activity.enableEdgeToEdge
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private var voiceCallback: MethodChannel.Result? = null
    private val reqVoice = 9142

    override fun onCreate(savedInstanceState: Bundle?) {
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "org.opennotes/voice")
            .setMethodCallHandler { call, res ->
                if (call.method == "systemMic") {
                    voiceCallback = res
                    val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                        putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                        putExtra(RecognizerIntent.EXTRA_PROMPT, "Speak your note")
                    }
                    try {
                        startActivityForResult(intent, reqVoice)
                    } catch (e: Exception) {
                        voiceCallback = null
                        res.error("NO_MIC", e.message, null)
                    }
                } else {
                    res.notImplemented()
                }
            }
    }

    @Deprecated("Legacy activity result")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == reqVoice && voiceCallback != null) {
            val cb = voiceCallback
            voiceCallback = null
            if (resultCode == Activity.RESULT_OK) {
                val list = data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
                cb?.success(list?.firstOrNull() ?: "")
            } else {
                cb?.success("")
            }
        }
    }
}
"""
for f in glob.glob("android/app/src/main/kotlin/**/MainActivity.kt", recursive=True):
    open(f, "w", encoding="utf-8").write(kt_code)

edge_items = """
        <item name="android:navigationBarColor">@android:color/transparent</item>
        <item name="android:statusBarColor">@android:color/transparent</item>
        <item name="android:windowLayoutInDisplayCutoutMode">shortEdges</item>
        <item name="android:enforceNavigationBarContrast">false</item>
        <item name="android:enforceStatusBarContrast">false</item>"""
for sp in glob.glob("android/app/src/main/res/values*/styles.xml"):
    st = open(sp, encoding="utf-8").read()
    if "enforceNavigationBarContrast" not in st:
        st = st.replace("</style>", edge_items + "\n    </style>", 1)
        open(sp, "w", encoding="utf-8").write(st)

for gp in ["android/app/build.gradle.kts", "android/app/build.gradle"]:
    if os.path.exists(gp):
        g = open(gp, encoding="utf-8").read()
        if "checkReleaseBuilds" not in g:
            block = "\n    lint {\n        checkReleaseBuilds = false\n        abortOnError = false\n    }\n" if gp.endswith(".kts") else "\n    lint {\n        checkReleaseBuilds false\n        abortOnError false\n    }\n"
            open(gp, "w", encoding="utf-8").write(g.replace("android {", "android {" + block, 1))
