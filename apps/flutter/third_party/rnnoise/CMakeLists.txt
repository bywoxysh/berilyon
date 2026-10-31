cmake_minimum_required(VERSION 3.14)
project(qubecord_rnnoise LANGUAGES C)
add_library(qubecord_rnnoise STATIC
  src/denoise.c src/rnn.c src/pitch.c src/kiss_fft.c src/celt_lpc.c
  src/nnet.c src/nnet_default.c src/parse_lpcnet_weights.c
  src/rnnoise_data.c src/rnnoise_tables.c)
target_compile_features(qubecord_rnnoise PRIVATE c_std_11)
target_include_directories(qubecord_rnnoise PUBLIC include PRIVATE src)
target_compile_definitions(qubecord_rnnoise PRIVATE RNNOISE_BUILD _USE_MATH_DEFINES)
if(MSVC)
  target_compile_options(qubecord_rnnoise PRIVATE /O2 /W0)
else()
  target_compile_options(qubecord_rnnoise PRIVATE -O2)
  target_link_libraries(qubecord_rnnoise PUBLIC m)
endif()
