allprojects {
    repositories {
        // Mirrors first (dl.google.com may be blocked/slow), officials as fallback.
        maven(url = "https://maven.aliyun.com/repository/google")
        maven(url = "https://maven.aliyun.com/repository/public")
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
// Optional, machine-specific CMake version override. Set it in the user-level
// ~/.gradle/gradle.properties (NOT local.properties, which Flutter rewrites):
//   local.cmakeVersion=4.2.3
// Plugins that build native code (e.g. `jni`) otherwise require the SDK's
// CMake 3.22.1, which can't be downloaded when dl.google.com is blocked.
// The matching cmake (and ninja) must be on PATH, e.g. Homebrew's.
val cmakeVersionOverride: String? =
    providers.gradleProperty("local.cmakeVersion").orNull

subprojects {
    if (cmakeVersionOverride != null) {
        plugins.withId("com.android.library") {
            extensions.configure<com.android.build.api.dsl.LibraryExtension> {
                externalNativeBuild.cmake.version = cmakeVersionOverride
            }
        }
    }
}

// Some plugins pin an old compileSdk (e.g. safe_device -> 34) that isn't installed
// and can't be downloaded when dl.google.com is blocked. Raise any library below
// this to an installed platform. compileSdk only affects which API stubs the plugin
// compiles against — minSdk/targetSdk and runtime behaviour are unchanged.
val minPluginCompileSdk = 36

subprojects {
    fun raiseCompileSdk() {
        extensions.findByType(com.android.build.api.dsl.LibraryExtension::class.java)?.let { ext ->
            val current = ext.compileSdk
            if (current == null || current < minPluginCompileSdk) {
                ext.compileSdk = minPluginCompileSdk
            }
        }
    }
    // The plugin sets its compileSdk while being evaluated, so override afterwards.
    if (state.executed) raiseCompileSdk() else afterEvaluate { raiseCompileSdk() }
}

subprojects {
    // Flutter plugins declare their own buildscript repositories (only
    // google()/mavenCentral()). This runs before their buildscript block, so the
    // mirrors end up in front of the plugin's own repositories.
    buildscript.repositories.apply {
        maven(url = "https://maven.aliyun.com/repository/google")
        maven(url = "https://maven.aliyun.com/repository/public")
        maven(url = "https://maven.aliyun.com/repository/gradle-plugin")
    }
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
