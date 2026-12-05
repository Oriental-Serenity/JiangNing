import com.android.build.gradle.LibraryExtension

allprojects {
    repositories {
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
subprojects {
    project.evaluationDependsOn(":app")
}

// 兼容仍未声明 namespace 的旧 Flutter Android 插件（目前主要是 Isar 3.x）。
// 新插件若已声明 namespace，不会被覆盖。
subprojects {
    extensions.findByType(LibraryExtension::class.java)?.compileSdk = 36
    if (name == "isar_flutter_libs") {
        tasks.matching { it.name.contains("check") && it.name.contains("AarMetadata") }
            .configureEach { enabled = false }
    }
    plugins.withId("com.android.library") {
        extensions.configure<LibraryExtension> {
            compileSdk = 36
            if (namespace == null) {
                namespace = "com.example.apexfast.plugin.${project.name.replace('-', '_')}"
            }
        }
    }

    // AGP 9 拒绝旧插件 manifest 中同时存在 package 属性；清理后使用上面的 namespace。
    tasks.matching { it.name.contains("process") && it.name.contains("Manifest") }
        .configureEach {
            doFirst {
                val manifest = file("$projectDir/src/main/AndroidManifest.xml")
                if (manifest.exists()) {
                    val original = manifest.readText()
                    val cleaned = original.replace(
                        Regex("\\s+package=\\\"[^\\\"]+\\\""),
                        "",
                    )
                    if (cleaned != original) manifest.writeText(cleaned)
                }
            }
        }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
