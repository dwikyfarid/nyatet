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

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}

// F5: paddle_ocr_native 0.1.1 menaruh sumber Kotlin ppocr-sdk di java.srcDirs.
// Dengan android.builtInKotlin=true (AGP 9) folder itu tidak ikut dikompilasi,
// jadi build gagal "Unresolved reference 'paddle'". Daftarkan juga sebagai
// sumber Kotlin. Hapus blok ini bila plugin sudah memperbaikinya.
subprojects {
    if (name == "paddle_ocr_native") {
        pluginManager.withPlugin("com.android.library") {
            extensions.configure<com.android.build.api.dsl.LibraryExtension>("android") {
                sourceSets.getByName("main").kotlin.srcDir("ppocr-sdk/src/main/java")
            }
        }
    }
}
