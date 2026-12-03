import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "mg.rakoto.ka7"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "mg.rakoto.ka7"
        // Android 7.1: youtubedl-android needs 7, and on 7.0 the yt-dlp
        // update cannot be downloaded (GitHub's release files use a Let's
        // Encrypt certificate, root known from 7.1.1): the embedded yt-dlp
        // soon fails on YouTube, so nothing downloads (KA-34).
        minSdk = maxOf(25, flutter.minSdkVersion)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // youtubedl-android runs Python and ffmpeg from native libraries: they must
    // be extracted on install.
    packaging {
        jniLibs {
            useLegacyPackaging = true
            // Store APK (tool/package_android.sh): only the processors of
            // KA7_ANDROID_ABIS. --target-platform limits Flutter's own
            // libraries, not our ffmpeg (jniLibs/) nor youtubedl-android's,
            // and the Flutter plugin resets ndk.abiFilters: the others are
            // excluded here (pickFirsts would win over excludes, so they only
            // name the kept processors).
            val abis = listOf("arm64-v8a", "armeabi-v7a", "x86", "x86_64")
            val kept = System.getenv("KA7_ANDROID_ABIS")
                ?.split(",")?.map { it.trim() }
            val prefixes = kept?.map { "lib/$it/" } ?: listOf("**/")
            // Our small ffmpeg (tool/android/build_ffmpeg.sh) replaces the
            // 37 MB one of youtubedl-android.
            pickFirsts += prefixes.flatMap { prefix ->
                listOf("libffmpeg.so", "libffprobe.so", "libffmpeg.zip.so")
                    .map { prefix + it }
            }
            if (kept != null) {
                excludes += abis.filter { it !in kept }.map { "lib/$it/**" }
            }
        }
    }

    // Release key, kept outside the project: ~/.config/ka7/key.properties
    // (KA7_KEY_PROPERTIES overrides the path, e.g. in CI), see ka7/CLAUDE.md.
    // Without it, release builds fall back to the debug key.
    val keyProperties = Properties().apply {
        val path = System.getenv("KA7_KEY_PROPERTIES")
            ?: "${System.getProperty("user.home")}/.config/ka7/key.properties"
        val file = File(path)
        if (file.exists()) file.inputStream().use { load(it) }
    }
    signingConfigs {
        if (keyProperties.isNotEmpty()) {
            create("release") {
                storeFile = file(keyProperties.getProperty("storeFile"))
                storePassword = keyProperties.getProperty("storePassword")
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
                ?: signingConfigs.getByName("debug")
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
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

dependencies {
    // yt-dlp, Python and ffmpeg embedded (Unlicense / LGPL builds).
    val youtubedlAndroid = "0.18.1"
    implementation("io.github.junkfood02.youtubedl-android:library:$youtubedlAndroid")
    implementation("io.github.junkfood02.youtubedl-android:ffmpeg:$youtubedlAndroid")
    // Writing into a folder the user picked (SD card included).
    implementation("androidx.documentfile:documentfile:1.0.1")
}
