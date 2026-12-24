# Salam Programming Language (2018-2026) - std/opencv native shim build
#
# Builds libsalam_opencv_shim, the library std/opencv loads at runtime.
# Programs look for it in $SALAM_OPENCV_SHIM, then next to their own
# executable, then on the system library path.
#
#   cmake -S native -B native/build -DCMAKE_BUILD_TYPE=Release
#   cmake --build native/build --config Release

cmake_minimum_required(VERSION 3.16)
project(salam_opencv_shim CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)
if(NOT CMAKE_BUILD_TYPE)
    set(CMAKE_BUILD_TYPE Release)
endif()

find_package(OpenCV 4 REQUIRED COMPONENTS core imgproc imgcodecs features2d objdetect videoio highgui dnn)

add_library(salam_opencv_shim SHARED opencv_shim.cpp)
target_link_libraries(salam_opencv_shim PRIVATE ${OpenCV_LIBS})
target_include_directories(salam_opencv_shim PRIVATE ${OpenCV_INCLUDE_DIRS})

# A static variant, for linking the shim into another native library.
add_library(salam_opencv_shim_static STATIC opencv_shim.cpp)
target_link_libraries(salam_opencv_shim_static PRIVATE ${OpenCV_LIBS})
target_include_directories(salam_opencv_shim_static PRIVATE ${OpenCV_INCLUDE_DIRS})
set_target_properties(salam_opencv_shim_static PROPERTIES OUTPUT_NAME salam_opencv_shim)

install(TARGETS salam_opencv_shim salam_opencv_shim_static
        RUNTIME DESTINATION bin
        LIBRARY DESTINATION lib
        ARCHIVE DESTINATION lib)
