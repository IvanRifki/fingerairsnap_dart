cmake_minimum_required(VERSION 3.18.1)

project(native_fingerprint)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# ============================================================
# Lokasi OpenCV SDK Android
# Struktur folder: <project_root>/opencv/sdk/native/jni
# CMakeLists.txt ada di:  android/app/CMakeLists.txt
# Sehingga relative path:  ../../opencv/sdk/native/jni
# ============================================================
set(OpenCV_DIR ${CMAKE_CURRENT_SOURCE_DIR}/../../opencv/sdk/native/jni)
find_package(OpenCV REQUIRED core imgproc features2d flann imgcodecs)

# ============================================================
# Definisikan shared library (.so) yang akan di-load oleh Dart FFI
# ============================================================
add_library(
    native_fingerprint
    SHARED
    src/main/cpp/native_fingerprint.cpp
)

# ============================================================
# Include headers OpenCV
# ============================================================
target_include_directories(native_fingerprint PRIVATE
    ${OpenCV_INCLUDE_DIRS}
)

# ============================================================
# Link: OpenCV modules + Android log library (untuk LOGI/LOGE)
# ============================================================
target_link_libraries(native_fingerprint
    ${OpenCV_LIBS}
    log
)

# ============================================================
# Optimization flags untuk Release build
# ============================================================
target_compile_options(native_fingerprint PRIVATE
    -O2
    -fvisibility=hidden   # Hanya fungsi dengan __attribute__((visibility("default"))) yang ter-expose
)
