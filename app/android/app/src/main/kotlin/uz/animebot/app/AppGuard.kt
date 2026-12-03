package uz.animebot.app

import android.content.Context
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.os.Build
import android.os.Debug
import java.io.File
import java.security.MessageDigest

/**
 * Qurilma va ilova yaxlitligini tekshiradi. Bo'sh ro'yxat = xavf yo'q.
 * Asosiy himoya baribir serverda: App Check (Play Integrity) soxta ilova/qurilma so'rovini rad etadi.
 * Bu qatlam esa buzilgan muhitda ilovaning o'zini ishlatmaydi.
 */
object AppGuard {
    private const val PACKAGE = "uz.animebot.app"

    fun check(ctx: Context): List<String> {
        val t = mutableListOf<String>()
        if (ctx.packageName != PACKAGE) t += "package"
        if (!signatureOk(ctx)) t += "signature"
        if (Debug.isDebuggerConnected() || Debug.waitingForDebugger()) t += "debugger"
        if (!BuildConfig.DEBUG && ctx.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0) t += "debuggable"
        if (rooted(ctx)) t += "root"
        if (hooked(ctx)) t += "hook"
        if (emulator()) t += "emulator"
        if (BuildConfig.GUARD_REQUIRE_PLAY && installer(ctx) != "com.android.vending") t += "installer"
        return t
    }

    // ── Imzo: build paytida GUARD_CERT_SHA256 da berilgan sertifikat(lar)dan biri bo'lishi shart ──
    private fun signatureOk(ctx: Context): Boolean {
        val allowed = BuildConfig.GUARD_CERT_SHA256.split(',').map { norm(it) }.filter { it.isNotEmpty() }
        // shortcut: pin berilmagan build'da imzo tekshirilmaydi; release AAB doim -P GUARD_CERT_SHA256 bilan build qilinadi
        if (allowed.isEmpty()) return true
        return certs(ctx).any { it in allowed }
    }

    @Suppress("DEPRECATION")
    private fun certs(ctx: Context): List<String> = try {
        val pm = ctx.packageManager
        val sigs = if (Build.VERSION.SDK_INT >= 28) {
            val info = pm.getPackageInfo(ctx.packageName, PackageManager.GET_SIGNING_CERTIFICATES).signingInfo
            when {
                info == null -> emptyArray()
                info.hasMultipleSigners() -> info.apkContentsSigners
                else -> info.signingCertificateHistory
            }
        } else {
            pm.getPackageInfo(ctx.packageName, PackageManager.GET_SIGNATURES).signatures
        }
        (sigs ?: emptyArray()).map { s ->
            MessageDigest.getInstance("SHA-256").digest(s.toByteArray()).joinToString("") { "%02X".format(it) }
        }
    } catch (_: Exception) {
        emptyList()
    }

    private fun norm(s: String) = s.replace(":", "").replace(" ", "").trim().uppercase()

    // ── Root ──
    private val suPaths = listOf(
        "/system/bin/su", "/system/xbin/su", "/sbin/su", "/system/su", "/su/bin/su", "/data/local/su",
        "/data/local/bin/su", "/data/local/xbin/su", "/system/sd/xbin/su", "/system/bin/failsafe/su",
        "/system/app/Superuser.apk", "/data/adb/magisk", "/data/adb/ksu", "/sbin/.magisk", "/cache/.disable_magisk",
    )
    private val rootApps = listOf(
        "com.topjohnwu.magisk", "io.github.vvb2060.magisk", "me.weishu.kernelsu", "eu.chainfire.supersu",
        "com.koushikdutta.superuser", "com.noshufou.android.su", "com.kingroot.kinguser",
    )

    private fun rooted(ctx: Context): Boolean {
        if (Build.TAGS?.contains("test-keys") == true) return true
        if (suPaths.any { File(it).exists() }) return true
        if (rootApps.any { installed(ctx, it) }) return true
        return System.getenv("PATH")?.split(':')?.any { File(it, "su").exists() } == true
    }

    // ── Hook / instrumentatsiya: Frida, Xposed/LSPosed, Substrate ──
    private val hookMarks = listOf("frida", "gadget", "xposed", "lsposed", "edxposed", "substrate", "riru")
    private val hookApps = listOf("de.robv.android.xposed.installer", "org.lsposed.manager", "org.meowcat.edxposed.manager")

    private fun hooked(ctx: Context): Boolean {
        try {
            if (File("/proc/self/maps").readLines().any { l -> hookMarks.any { l.contains(it, ignoreCase = true) } }) return true
        } catch (_: Exception) {}
        // Frida ichki oqimlari
        try {
            File("/proc/self/task").listFiles()?.forEach { task ->
                val name = File(task, "comm").readText().trim()
                if (name == "gum-js-loop" || name.startsWith("pool-frida") || name.contains("frida")) return true
            }
        } catch (_: Exception) {}
        // Frida server porti 27042/27043 (hex 69A2/69A3)
        try {
            if (File("/proc/net/tcp").readLines().any { it.contains(":69A2 ") || it.contains(":69A3 ") }) return true
        } catch (_: Exception) {}
        try {
            Class.forName("de.robv.android.xposed.XposedBridge")
            return true
        } catch (_: Throwable) {}
        if (Throwable().stackTrace.any {
                it.className.startsWith("de.robv.android.xposed") || it.className.startsWith("com.saurik.substrate")
            }) return true
        return hookApps.any { installed(ctx, it) }
    }

    // ── Emulator ──
    private fun emulator(): Boolean {
        val fp = Build.FINGERPRINT.lowercase()
        val model = Build.MODEL.lowercase()
        val hw = Build.HARDWARE.lowercase()
        val product = Build.PRODUCT.lowercase()
        return fp.startsWith("generic") || fp.startsWith("unknown") || fp.contains("emulator") ||
            model.contains("google_sdk") || model.contains("emulator") || model.contains("android sdk built for") ||
            hw.contains("goldfish") || hw.contains("ranchu") || hw.contains("vbox86") ||
            product.contains("sdk_gphone") || product.contains("vbox86p") || product.contains("emulator") ||
            Build.MANUFACTURER.contains("Genymotion", ignoreCase = true) ||
            File("/dev/qemu_pipe").exists() || File("/dev/socket/qemud").exists()
    }

    private fun installed(ctx: Context, pkg: String): Boolean = try {
        ctx.packageManager.getPackageInfo(pkg, 0)
        true
    } catch (_: Exception) {
        false
    }

    @Suppress("DEPRECATION")
    private fun installer(ctx: Context): String? = try {
        if (Build.VERSION.SDK_INT >= 30) ctx.packageManager.getInstallSourceInfo(ctx.packageName).installingPackageName
        else ctx.packageManager.getInstallerPackageName(ctx.packageName)
    } catch (_: Exception) {
        null
    }
}
