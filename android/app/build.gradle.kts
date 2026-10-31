plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.tjconnect.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // Required by flutter_local_notifications (uses java.time APIs
        // that need desugaring on minSdk 24).
        isCoreLibraryDesugaringEnabled = true
    }

    dependencies {
        coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    }

    // TJ Connect day-1 signing key. The CI workflow decodes the
    // KEYSTORE_BASE64 secret into android/app/tjconnect.keystore and passes
    // the passwords via environment variables. The keystore file itself
    // is never committed to the repo (see .gitignore). Without it,
    // builds fall back to the standard debug key (local development
    // only) - never ship a build signed with a different key, or
    // installed users would need to uninstall before updating.
    val tjconnectKeystoreFile = file("tjconnect.keystore")
    if (tjconnectKeystoreFile.exists()) {
        signingConfigs.create("tjconnect") {
            storeFile = tjconnectKeystoreFile
            storePassword = System.getenv("KEYSTORE_STORE_PASSWORD")
            keyAlias = "tjconnect"
            keyPassword = System.getenv("KEYSTORE_KEY_PASSWORD")
        }
    }

    defaultConfig {
        applicationId = "com.tjconnect.app"
        // TJ Connect fixed: minSdk 24, targetSdk 36 (do not change without
        // a new release plan).
        minSdk = 24
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        debug {
            if (tjconnectKeystoreFile.exists()) {
                signingConfig = signingConfigs.getByName("tjconnect")
            }
        }
        release {
            // TJ Connect: NO shrinking, NO compression - an uncompressed
            // build is mandatory (a compressed build previously crashed
            // on the user's phone). R8 / resource shrinking stay OFF.
            isMinifyEnabled = false
            isShrinkResources = false
            if (tjconnectKeystoreFile.exists()) {
                signingConfig = signingConfigs.getByName("tjconnect")
            } else {
                signingConfig = signingConfigs.getByName("debug")
            }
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
