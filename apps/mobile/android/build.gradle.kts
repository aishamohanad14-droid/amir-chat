subprojects {
    buildscript.repositories.maven {
        url = java.io.File(
            System.getProperty("user.home"),
            ".gradle/mysyria-maven-cache",
        ).toURI()
    }
    buildscript.configurations.configureEach {
        resolutionStrategy.force(
            "com.android.tools.build:gradle:9.0.1",
            "org.jetbrains.kotlin:kotlin-gradle-plugin:2.3.20",
        )
    }
}

allprojects {
    configurations.configureEach {
        resolutionStrategy.eachDependency {
            // The configured Maven mirrors do not contain this AndroidX patch.
            if (
                requested.group == "androidx.annotation" &&
                requested.name == "annotation-jvm" &&
                requested.version == "1.8.2"
            ) {
                useVersion("1.10.0")
            }
        }
    }
    repositories {
        maven {
            url = java.io.File(
                System.getProperty("user.home"),
                ".gradle/mysyria-maven-cache",
            ).toURI()
        }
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
