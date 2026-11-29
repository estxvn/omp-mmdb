if(POLICY CMP0170)
	cmake_policy(SET CMP0170 NEW)
endif()
include(FetchContent)

# Populate sources first. The parent adds only the projects it links, using
# EXCLUDE_FROM_ALL with CMake 3.24, and configures the Pawn compiler separately.
function(omp_mmdb_declare_dependency name repository revision)
	FetchContent_Declare(${name}
		GIT_REPOSITORY "https://github.com/${repository}.git"
		GIT_TAG "${revision}"
		GIT_SUBMODULES ""
		SOURCE_SUBDIR _omp_mmdb_source_only
		${ARGN})
endfunction()

omp_mmdb_declare_dependency(libmaxminddb maxmind/libmaxminddb 4a3d17a621c0ebcb81498fd34d313f67fd940ab5)
omp_mmdb_declare_dependency(omp_sdk openmultiplayer/open.mp-sdk 08cc69a32d96c0eb8fe063d26c78259e54ca853f)
omp_mmdb_declare_dependency(pawn openmultiplayer/compiler 29f1a8c7fd2e01929807cd8c50353fbc93bbd651)

# Even core-only builds install the same third-party license set.
FetchContent_MakeAvailable(libmaxminddb omp_sdk pawn)

# Preserve the pinned parents' Gitlinks and their expected relative layouts.
# A parent source override supplies its complete tree, including these paths.
function(omp_mmdb_declare_nested_dependency name parent relative_path repository revision)
	set(source_dir "${${parent}_SOURCE_DIR}/${relative_path}")
	string(TOUPPER "${parent}" parent_key)
	string(TOUPPER "${name}" key)
	if(FETCHCONTENT_SOURCE_DIR_${parent_key})
		set(FETCHCONTENT_SOURCE_DIR_${key} "${source_dir}" PARENT_SCOPE)
	elseif(FETCHCONTENT_SOURCE_DIR_${key})
		message(FATAL_ERROR "Override ${name} as part of FETCHCONTENT_SOURCE_DIR_${parent_key} to preserve its relative path")
	endif()
	omp_mmdb_declare_dependency(${name} "${repository}" "${revision}" SOURCE_DIR "${source_dir}")
endfunction()

set(mmdb_fixture_revision_pin dc32db5525f9c42ab7006ab3f13c69330b814dd1)
omp_mmdb_declare_nested_dependency(glm omp_sdk lib/glm g-truc/glm bf71a834948186f4097caa076cd2663c69a10e1e)
omp_mmdb_declare_nested_dependency(robin_hood_hashing omp_sdk lib/robin-hood-hashing martinus/robin-hood-hashing 9145f963d80d6a02f0f96a47758050a89184a3ed)
omp_mmdb_declare_nested_dependency(span_lite omp_sdk lib/span-lite martinmoene/span-lite cbb9c3c5162a0d7018c7b3e053153a04d4fbbbb9)
omp_mmdb_declare_nested_dependency(string_view_lite omp_sdk lib/string-view-lite martinmoene/string-view-lite 3d2a4a7ebcc5dbdd55bd00026075c574a13c861b)
omp_mmdb_declare_nested_dependency(libtap libmaxminddb t/libtap zorgnax/libtap b53e4ef5257f80e881762b6143834d8aae29da1a)
omp_mmdb_declare_nested_dependency(maxmind_db libmaxminddb t/maxmind-db maxmind/MaxMind-DB "${mmdb_fixture_revision_pin}")
FetchContent_MakeAvailable(glm robin_hood_hashing span_lite string_view_lite libtap maxmind_db)

set(mmdb_default_fixture_dir "${libmaxminddb_SOURCE_DIR}/t/maxmind-db/test-data")
set(MMDB_FIXTURE_DIR "${mmdb_default_fixture_dir}" CACHE PATH "Redistributable MaxMind synthetic fixtures")

# The separate Pawn build and the integration and performance runners consume
# the configured paths, including FetchContent overrides and paths with spaces.
set(mmdb_fixture_revision null)
if(MMDB_FIXTURE_DIR STREQUAL mmdb_default_fixture_dir AND NOT FETCHCONTENT_SOURCE_DIR_LIBMAXMINDDB)
	set(mmdb_fixture_revision "\"${mmdb_fixture_revision_pin}\"")
endif()
set(mmdb_dependency_paths "{}")
set(mmdb_path_pawn "${pawn_SOURCE_DIR}")
set(mmdb_path_sdk "${omp_sdk_SOURCE_DIR}")
set(mmdb_path_maxminddb "${libmaxminddb_SOURCE_DIR}")
set(mmdb_path_fixtures "${MMDB_FIXTURE_DIR}")
foreach(key IN ITEMS pawn sdk maxminddb fixtures)
	string(REPLACE "\\" "\\\\" path "${mmdb_path_${key}}")
	string(REPLACE "\"" "\\\"" path "${path}")
	string(JSON mmdb_dependency_paths SET "${mmdb_dependency_paths}" "${key}" "\"${path}\"")
endforeach()
string(JSON mmdb_dependency_paths SET "${mmdb_dependency_paths}" fixture_revision "${mmdb_fixture_revision}")
file(GENERATE OUTPUT "${CMAKE_CURRENT_BINARY_DIR}/dependency-paths.json" CONTENT "${mmdb_dependency_paths}\n")
