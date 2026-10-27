import com.android.build.api.variant.LibraryAndroidComponentsExtension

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
// Firebase Messaging 14 usa SDK 33, pero sus dependencias requieren SDK 34+.
// Lo alineamos con el SDK 36 del proyecto sin reducir versiones más recientes.
subprojects {
    if (name == "firebase_messaging") {
        plugins.withId("com.android.library") {
            extensions.configure<LibraryAndroidComponentsExtension> {
                finalizeDsl { library ->
                    library.compileSdk = maxOf(library.compileSdk ?: 0, 36)
                }
            }
        }
    }
}
subprojects {
    afterEvaluate {
        val androidExtension = extensions.findByName("android")
        if (androidExtension != null) {
            val setCompileSdkVersion = androidExtension.javaClass.getMethod(
                "compileSdkVersion",
                Int::class.javaPrimitiveType,
            )
            setCompileSdkVersion.invoke(androidExtension, 37)
        }
    }

    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
