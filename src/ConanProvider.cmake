# Extend cmake-conan's provider after it has registered its implementation.
function(_project_options_msvc_runtime_version output)
  set(_version "${CMAKE_VS_PLATFORM_TOOLSET_VERSION}")
  if(NOT _version)
    set(_version "$ENV{VCToolsVersion}")
  endif()

  if(NOT _version)
    foreach(_directory IN LISTS CMAKE_CXX_IMPLICIT_LINK_DIRECTORIES CMAKE_C_IMPLICIT_LINK_DIRECTORIES)
      string(REPLACE "\\" "/" _directory "${_directory}")
      if(_directory MATCHES "/[Mm][Ss][Vv][Cc]/(14[.][0-9]+)")
        set(_version "${CMAKE_MATCH_1}")
        break()
      endif()
    endforeach()
  endif()

  if(NOT _version)
    set(_program_files_variable "ProgramFiles(x86)")
    set(_vswhere "$ENV{${_program_files_variable}}/Microsoft Visual Studio/Installer/vswhere.exe")
    if(EXISTS "${_vswhere}")
      execute_process(
        COMMAND "${_vswhere}" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64
                -property installationPath
        RESULT_VARIABLE _result
        OUTPUT_VARIABLE _installation
        OUTPUT_STRIP_TRAILING_WHITESPACE ERROR_QUIET
      )
      set(_version_file "${_installation}/VC/Auxiliary/Build/Microsoft.VCToolsVersion.default.txt")
      if(_result STREQUAL "0" AND EXISTS "${_version_file}")
        file(READ "${_version_file}" _version LIMIT 64)
        string(STRIP "${_version}" _version)
      endif()
    endif()
  endif()

  if(_version MATCHES "^14[.]([0-9])")
    set("${output}" "v14${CMAKE_MATCH_1}" PARENT_SCOPE)
  else()
    set("${output}" "" PARENT_SCOPE)
  endif()
endfunction()

macro(_project_options_conan_provide_dependency method package_name)
  if(CMAKE_SYSTEM_NAME STREQUAL "Windows"
     AND ((CMAKE_CXX_COMPILER_ID STREQUAL "Clang" AND CMAKE_CXX_SIMULATE_ID STREQUAL "MSVC")
          OR (CMAKE_C_COMPILER_ID STREQUAL "Clang" AND CMAKE_C_SIMULATE_ID STREQUAL "MSVC"))
     AND CONAN_HOST_PROFILE STREQUAL "default;auto-cmake"
     AND NOT CONAN_INSTALL_ARGS MATCHES "compiler[.]runtime_version="
  )
    _project_options_msvc_runtime_version(_project_options_runtime_version)
    if(_project_options_runtime_version)
      list(APPEND CONAN_INSTALL_ARGS -s:h "compiler.runtime_version=${_project_options_runtime_version}")
    else()
      message(WARNING "Could not determine the MSVC toolset for Clang. Set compiler.runtime_version in INSTALL_ARGS.")
    endif()
  endif()
  conan_provide_dependency("${method}" "${package_name}" ${ARGN})
endmacro()

if(EXISTS "${CMAKE_SOURCE_DIR}/conanfile.py" OR EXISTS "${CMAKE_SOURCE_DIR}/conanfile.txt")
  cmake_language(
    SET_DEPENDENCY_PROVIDER _project_options_conan_provide_dependency
    SUPPORTED_METHODS FIND_PACKAGE
  )
endif()
