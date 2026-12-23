allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    // Older Flutter plugins declare their own Android and Kotlin build tools.
    // Use the toolchain already loaded by settings.gradle.kts for these modules.
    buildscript.configurations.named("classpath") {
        resolutionStrategy.force(
            "com.android.tools.build:gradle:${com.android.Version.ANDROID_GRADLE_PLUGIN_VERSION}",
            "org.jetbrains.kotlin:kotlin-gradle-plugin:2.4.20"
        )
    }
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
    // audioplayers_android 4.x pins API 33, below its AndroidX dependencies.
    if (name == "audioplayers_android") {
        plugins.withId("com.android.library") {
            extensions.getByType<com.android.build.api.variant.LibraryAndroidComponentsExtension>()
                .finalizeDsl { it.compileSdk = 36 }
        }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
