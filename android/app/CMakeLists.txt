cmake_minimum_required(VERSION 3.22.1)
project(native_audio_logic)
add_library(native_audio_logic SHARED native_audio.cpp)
target_link_libraries(native_audio_logic android log OpenSLES)