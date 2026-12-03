import java.util.Properties

// Play upload kaliti: android/key.properties (gitda yo'q). Bo'lmasa release debug kalit bilan imzolanadi (Play qabul qilmaydi).
val keyProps = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}

// Ruxsat etilgan imzolar (SHA-256, ochiq ma'lumot). 6B74..: Play'dan o'rnatilgan APK'dan olingan haqiqiy Play kaliti;
// 885B..: upload kaliti (lokal sinov); 2EEF../AB92..: Console'dagi klassik/postkvant yozuvlar.
val RELEASE_CERTS = "6B74DD442050CF691DB59E5FC1569C3491D83F2CE327C0FA1014E69E76CD6D2B;" +
    "885B2D990454F91C5BACF5B7A6BD08821B70C1661C3BF52945E0CD2A470DEBEB;" +
    "2EEF6A63B0F7072C1CEA48DE5136E413C737EE78C60B3BD2933BFEB1C57529B3;" +
    "AB923DA4A0A9E02C6CD7F90B1EB64CC8239ADB77BDB81D6B8AEC9E1CF96612D8"

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "uz.animebot.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "uz.animeofficial.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // AdMob app ID: flutter build apk -P ADMOB_APP_ID=ca-app-pub-xxx~yyy (sukut: Google test ID)
        manifestPlaceholders["admobAppId"] =
            (project.findProperty("ADMOB_APP_ID") as String?) ?: "ca-app-pub-3940256099942544~3347511713"
        // Guard: ruxsat etilgan imzo sertifikatlari SHA-256 (vergul bilan). Play'ga chiqqanda
        // Play Console > App signing'dagi "App signing key" SHA-256 ham qo'shilishi SHART, aks holda ilova yopiladi.
        // Ajratuvchi ";" (flutter -P vergul bilan bo'lib yuboradi).
        buildConfigField("String", "GUARD_CERT_SHA256",
            "\"${(project.findProperty("GUARD_CERT_SHA256") as String?) ?: RELEASE_CERTS}\"")
        // true: faqat Play Market'dan o'rnatilgan nusxa ishlaydi
        buildConfigField("boolean", "GUARD_REQUIRE_PLAY",
            ((project.findProperty("GUARD_REQUIRE_PLAY") as String?) ?: "false"))
    }

    buildFeatures {
        buildConfig = true
    }

    signingConfigs {
        if (keyProps.containsKey("storeFile")) {
            create("upload") {
                storeFile = file(keyProps.getProperty("storeFile"))
                storePassword = keyProps.getProperty("storePassword")
                keyAlias = keyProps.getProperty("keyAlias")
                keyPassword = keyProps.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("upload") ?: signingConfigs.getByName("debug")
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
            // AnimeUZ AdMob app ID (debug'da defaultConfig'dagi Google test ID qoladi)
            manifestPlaceholders["admobAppId"] =
                (project.findProperty("ADMOB_APP_ID") as String?) ?: "ca-app-pub-8976158462720093~3653510712"
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
