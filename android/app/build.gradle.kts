plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.nanowave"
    compileSdk = 36 // flutter.compileSdkVersion
    // Bạn nên để số phiên bản trong ngoặc kép ""
    ndkVersion = "26.3.11579264"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.example.nanowave"
        minSdk = flutter.minSdkVersion
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // --- THÊM KHỐI NÀY ĐỂ CẤU HÌNH BIẾN CHO CMAKE ---
        externalNativeBuild {
            cmake {
                // Tối ưu cho chip Samsung Tab A9 (64-bit)
                abiFilters.addAll(listOf("arm64-v8a", "armeabi-v7a"))
                // Cấu hình C++ chuẩn để dùng với Superpowered/Rubber Band
                arguments("-DANDROID_STL=c++_static")
            }
        }
    }

    // --- THÊM KHỐI NÀY ĐỂ CHỈ ĐỊNH ĐƯỜNG DẪN FILE CMAKE ---
    externalNativeBuild {
        cmake {
            // Khai báo phiên bản CMake bạn đã tải (ví dụ 3.22.1)
            version = "4.2.1"
            path = file("CMakeLists.txt")
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}