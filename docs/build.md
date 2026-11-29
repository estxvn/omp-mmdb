# Building and testing

Use Git, CMake 3.24 or newer and a C++20 toolchain. CMake uses FetchContent to retrieve open.mp SDK, the Pawn compiler and libmaxminddb at the full commits recorded in `cmake/Dependencies.cmake`. CMake also retrieves the nested dependencies, including the synthetic MaxMind-DB fixtures, at the commits pinned in the SDK and libmaxminddb trees.

The default dependency location is `_deps/` in the build directory. After a successful online configuration, repeat the same configuration in that build directory with `-DFETCHCONTENT_FULLY_DISCONNECTED=ON` to work offline. Quote build-directory paths that contain spaces. CMake writes `dependency-paths.json` in the build directory for tooling that uses the resolved sources and fixtures. `MMDB_FIXTURE_DIR` can select a separate fixture directory. When reusing a cache previously configured with a different dependency root, including a pre-migration build, add `-U MMDB_FIXTURE_DIR` to the configure command to select the default fixture path again. A parent source override such as `FETCHCONTENT_SOURCE_DIR_LIBMAXMINDDB` must contain its nested dependency sources at the original relative paths.

## Windows x86

```powershell
cmake -S . -B build -A Win32
cmake --build build --config Release --parallel
ctest --test-dir build -C Release --output-on-failure
cmake --install build --config Release --prefix stage
```

## Linux x86

Install the 32-bit C and C++ development libraries. The CI configuration uses GCC multilib and Ninja.

```sh
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_C_FLAGS=-m32 -DCMAKE_CXX_FLAGS=-m32 \
  -DCMAKE_EXE_LINKER_FLAGS=-m32 -DCMAKE_MODULE_LINKER_FLAGS=-m32
cmake --build build --parallel
ctest --test-dir build --output-on-failure
cmake --install build --prefix stage
```

The stage contains the component under `components/` and the Pawn header under `include/`. Use `-DMMDB_BUILD_COMPONENT=OFF` for host builds that exercise the C++ core and Pawn memory boundary without compiling the x86 component.

## Generated libmaxminddb reader

CMake applies the IEEE 754 decoder substitutions and the cleanup fixes to a build-directory copy of `maxminddb.c` from the pinned upstream revision. Each substitution requires exactly one match and fails configuration if its expected source changes. [Audit 5.2.3B findings](https://github.com/itskoleban/omp-mmdb/issues/24#issuecomment-7114325886)

The upstream libmaxminddb fixes belong in description metadata initialization and cleanup, and in Windows mapping acquisition, which should publish the view only after a successful `WSAStartup`. Drop the cleanup substitutions when a reviewed dependency update incorporates both fixes.

## Sanitizers and fuzzing

For Linux Clang, use `-DMMDB_SANITIZERS=ON -DMMDB_BUILD_FUZZERS=ON -DMMDB_BUILD_COMPONENT=OFF`, then run CTest and the `omp_mmdb_parser_fuzz` and `omp_mmdb_native_fuzz` targets with copies of the seed corpora. Use `-DMMDB_THREAD_SANITIZER=ON` in a separate build. ThreadSanitizer covers concurrent immutable snapshots during replacement.

## Real-server lifecycle integration

The [build workflow](../.github/workflows/build.yml) builds `pawncc` from `source/compiler` under the `pawn` path in `dependency-paths.json`. The [integration runner](../scripts/openmp_integration.py) compiles the example and runs the packaged component under real open.mp. Pass `--build-dir` to select the configured build directory for the fixtures. The runner defaults to `build/` under the source root. [Fixture provenance](../tests/FIXTURES.md).

The integration records MMDB status codes inside the exit callbacks for filterscript reload and ordinary unload, and for `gmx`. It checks that replacement scripts start with empty namespaces and that the server exits normally. The store test checks that detaching one script releases its mapping and that clearing the service releases the remaining mappings when no snapshot owns them.

With the digest-verified open.mp v1.6.7.3218 archive, the runner also checks that `mmdb_is_loaded` and `mmdb_get_ip_version` return `MMDB_INVALID_ARGUMENT` in both callbacks during full server shutdown. This is an observation for that archive. The [public contract](api.md#database-management) leaves native availability during full shutdown unspecified. Runs with `--server-dir` skip the final native probes and still require a clean exit.
