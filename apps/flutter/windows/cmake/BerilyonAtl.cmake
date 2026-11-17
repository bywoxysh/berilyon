# flutter_secure_storage_windows 4.2.2 includes atlstr.h but does not declare
# an ATL include directory. Bind it to the compiler CMake actually selected,
# rather than to vswhere's latest/default toolset or a different VS instance.
function(berilyon_configure_atl target)
  if(NOT MSVC)
    return()
  endif()
  get_filename_component(compiler_dir "${CMAKE_CXX_COMPILER}" DIRECTORY)
  get_filename_component(toolset_dir "${compiler_dir}/../../.." ABSOLUTE)
  get_filename_component(target_arch "${compiler_dir}" NAME)
  string(TOLOWER "${target_arch}" target_arch)
  if(NOT target_arch MATCHES "^(x64|x86|arm64)$")
    message(FATAL_ERROR "Cannot resolve ATL for MSVC compiler: ${CMAKE_CXX_COMPILER}")
  endif()
  set(atl_include "${toolset_dir}/atlmfc/include")
  set(atl_lib "${toolset_dir}/atlmfc/lib/${target_arch}")
  foreach(required "${atl_include}/atlstr.h" "${atl_include}/atlbase.h" "${atl_lib}/atls.lib")
    if(NOT EXISTS "${required}")
      message(FATAL_ERROR
        "ATL for the active MSVC toolset is missing: ${required}\n"
        "Active compiler: ${CMAKE_CXX_COMPILER}\n"
        "Install C++ ATL for this compiler version and target architecture. "
        "ATL installed for another MSVC version is not sufficient.")
    endif()
  endforeach()
  message(STATUS "Berilyon ATL compiler: ${CMAKE_CXX_COMPILER}")
  message(STATUS "Berilyon ATL include: ${atl_include}")
  message(STATUS "Berilyon ATL library directory: ${atl_lib}")
  target_include_directories(${target} SYSTEM PRIVATE "${atl_include}")
  # ATL headers select their static support library via MSVC #pragma comment.
  target_link_directories(${target} PRIVATE "${atl_lib}")
endfunction()
