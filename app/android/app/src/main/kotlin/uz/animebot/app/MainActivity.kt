package uz.animebot.app

import android.os.Bundle
import android.os.Process
import android.util.Log
import android.widget.Toast
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    @Volatile private var watching = true

    override fun onCreate(savedInstanceState: Bundle?) {
        // Flutter ishga tushishidan oldin: buzilgan muhitda ilova umuman ochilmaydi
        if (blocked(AppGuard.check(this))) {
            super.onCreate(null)
            return
        }
        super.onCreate(savedInstanceState)
        // Ilova ochilgandan keyin ulanadigan Frida/debugger'ni ham ushlash uchun fon tekshiruvi
        Thread {
            while (watching) {
                try { Thread.sleep(15_000) } catch (_: InterruptedException) { return@Thread }
                val t = AppGuard.check(applicationContext)
                if (t.isNotEmpty()) runOnUiThread { blocked(t) }
            }
        }.apply { isDaemon = true; name = "ag" }.start()
    }

    override fun onDestroy() {
        watching = false
        super.onDestroy()
    }

    /** true = ilova yopiladi. Debug build'da faqat logga yoziladi, aks holda sinab bo'lmaydi. */
    private fun blocked(threats: List<String>): Boolean {
        if (threats.isEmpty()) return false
        Log.w("AppGuard", "xavf: $threats")
        if (BuildConfig.DEBUG) return false
        watching = false
        Toast.makeText(this, "Xavfsizlik: ilova bu qurilmada ishlamaydi", Toast.LENGTH_LONG).show()
        finishAndRemoveTask()
        window.decorView.postDelayed({ Process.killProcess(Process.myPid()) }, 1500)
        return true
    }
}
