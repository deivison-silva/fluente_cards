import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing: android/key.properties (never committed) points to the
// release keystore. See android/key.properties.example and the README.
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties().apply {
    if (keystorePropertiesFile.exists()) {
        FileInputStream(keystorePropertiesFile).use { load(it) }
    }
}

android {
    namespace = "dev.deivisonsilva.fluent_cards"
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Required by flutter_local_notifications (java.time on old Android).
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "dev.deivisonsilva.fluent_cards"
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
    }

    // `flutter build apk --target-platform android-arm64` only filters
    // Flutter's own libraries; prebuilt ones (ML Kit's translator, ~16 MB per
    // ABI) would still ship for every ABI. Leave the others out of the APK.
    // (abiFilters can't do it: the Flutter plugin resets them.)
    val allAbis = mapOf(
        "android-arm" to "armeabi-v7a",
        "android-arm64" to "arm64-v8a",
        "android-x64" to "x86_64",
    )
    val chosenAbis = (project.findProperty("target-platform") as String?)
        ?.split(",")
        ?.mapNotNull { allAbis[it.trim()] }
        .orEmpty()
    if (chosenAbis.isNotEmpty()) {
        packaging {
            jniLibs {
                (allAbis.values + "x86" - chosenAbis.toSet()).forEach {
                    excludes += "lib/$it/**"
                }
            }
        }
    }

    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = keystoreProperties.getProperty("storeFile")?.let { file(it) }
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            // CI has no keystore and signs with the debug key only to check
            // the build; local release builds require key.properties (see the
            // check at the end of this file).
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // FileProvider, to share a backup copy.
    implementation("androidx.core:core-ktx:1.15.0")
}

flutter {
    source = "../.."
}

// A debug-signed APK on the phone can never be updated by one signed with the
// release key (Android refuses it), and uninstalling erases the on-device deck.
// So a local release build stops right away without android/key.properties.
// `flutter build` runs Gradle quietly, which would hide a mere warning. CI
// (GitHub Actions sets CI=true) still builds, signed with the debug key.
tasks.configureEach {
    if (name == "preReleaseBuild") {
        doFirst {
            if (!keystorePropertiesFile.exists() && System.getenv("CI") == null) {
                throw GradleException(
                    "android/key.properties não encontrado. Crie a chave de " +
                        "release (veja android/key.properties.example e a seção " +
                        "'Instalar no Android' do README) antes de gerar o APK.",
                )
            }
        }
    }
}
