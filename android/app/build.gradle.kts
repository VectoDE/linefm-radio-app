import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Flutter passes --dart-define values as a comma-separated list of
// base64-encoded KEY=VALUE pairs in the project property "dart-defines".
val screenshotMode: Boolean =
    (project.findProperty("dart-defines") as String?)
        .orEmpty()
        .split(",")
        .filter { it.isNotBlank() }
        .map { String(Base64.getDecoder().decode(it)) }
        .any { it == "SCREENSHOT_MODE=true" }

if (screenshotMode && gradle.startParameter.taskNames.any { it.contains("Release") }) {
    throw GradleException("SCREENSHOT_MODE is for debug and profile capture builds only")
}

android {
    namespace = "de.linefm.app"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "de.linefm.app"
        // Android 8.0 (API 26): older releases get no security updates.
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        // Version from pubspec.yaml (CI sets the build number via --build-number).
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["appLabel"] = "LINEFM Radio"
        // Screenshot builds (--dart-define=SCREENSHOT_MODE=true) get their own
        // application id and label, so they install next to the regular app
        // without touching its data. Release builds refuse the mode (above).
        if (screenshotMode) {
            applicationIdSuffix = ".screenshots"
            manifestPlaceholders["appLabel"] = "LINEFM Screenshots"
        }
    }

    // Sign only if android/key.properties exists; otherwise the release
    // stays unsigned (CI without secrets still builds).
    val keyProperties = Properties()
    val keyPropertiesFile = rootProject.file("key.properties")
    if (keyPropertiesFile.exists()) {
        keyPropertiesFile.inputStream().use { keyProperties.load(it) }
    }

    signingConfigs {
        if (keyPropertiesFile.exists()) {
            create("release") {
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
                storeFile = file(keyProperties.getProperty("storeFile"))
                storePassword = keyProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
            if (keyPropertiesFile.exists()) {
                signingConfig = signingConfigs.getByName("release")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
        // Zero-warning rule for the app's own Kotlin sources.
        allWarningsAsErrors = true
    }
}

flutter {
    source = "../.."
}

dependencies {
    // MediaBrowserCompat for the widget play button; same version as audio_service.
    implementation("androidx.media:media:1.8.0")
}
