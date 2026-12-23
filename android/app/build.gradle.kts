import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val signingFile = rootProject.file("key.properties")
val uploadSigning = Properties().apply {
    if (signingFile.isFile) signingFile.inputStream().use { load(it) }
}

// Android plays scheduled Adhan from raw resources. Use the same recordings as Flutter previews.
val adhanResources = layout.buildDirectory.dir("generated/adhanRes")
val syncAdhanResources by tasks.registering(Sync::class) {
    from(rootProject.file("../assets/audio/adhan")) {
        include("*.mp3")
        into("raw")
    }
    into(adhanResources)
}
tasks.named("preBuild") { dependsOn(syncAdhanResources) }

android {
    sourceSets.getByName("main").res.srcDir(adhanResources.get().asFile)
    namespace = "io.github.mohamaddib147.salattime"
    compileSdk = flutter.compileSdkVersion
    // Pinned above flutter.ndkVersion: several plugins (android_alarm_manager_plus,
    // audio_session, audioplayers_android, flutter_local_notifications, geolocator_android,
    // home_widget, just_audio, path_provider_android, permission_handler_android,
    // shared_preferences_android, url_launcher_android) require NDK 27.0.12077973,
    // newer than what this Flutter version defaults to. NDKs are backward compatible.
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
        // Required by flutter_local_notifications.
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "io.github.mohamaddib147.salattime"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            storeFile = uploadSigning.getProperty("storeFile")?.let { rootProject.file(it) }
            storePassword = uploadSigning.getProperty("storePassword")
            keyAlias = uploadSigning.getProperty("keyAlias")
            keyPassword = uploadSigning.getProperty("keyPassword")
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            proguardFiles("proguard-rules.pro")
        }
    }
}

val hasUploadCredentials = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
    .all { !uploadSigning.getProperty(it).isNullOrBlank() }
tasks.matching { it.name == "preReleaseBuild" }.configureEach {
    doFirst {
        check(hasUploadCredentials) { "Release signing requires storeFile, storePassword, keyAlias and keyPassword in android/key.properties." }
    }
}

flutter {
    source = "../.."
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_11)
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
