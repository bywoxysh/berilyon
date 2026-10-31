# RNNoise dependency

Unmodified Xiph RNNoise source: commit
`372f7b4b76cde4ca1ec4605353dd17898a99de38`.
Source: https://github.com/xiph/rnnoise/tree/372f7b4b76cde4ca1ec4605353dd17898a99de38

The generated `src/rnnoise_data.c` and `.h` come from the upstream model
`rnnoise_data-0b50c45.tar.gz`, referenced by that commit's `model_version`:
https://media.xiph.org/rnnoise/models/rnnoise_data-0b50c45.tar.gz
Only runtime source/include directories, AUTHORS, COPYING, README and model
version are retained. CMakeLists.txt is QubeCord's build integration.

The browser uses the matching prebuilt `@jitsi/rnnoise-wasm@0.2.1`
`dist/rnnoise-sync.js`, unchanged, from the npm package. Its gitHead is
`cb529a59a8478fe604e57986fc96afdaecfa6fb7`; its RNNoise submodule is the commit
above. npm tarball integrity:
`sha512-iEj77www43pS2Yq+cfLZb+hFuI7L5ccisBzzPMcOjjLsG4/LAlkD1CY58/8gc84nHdLBGmD/OPIWGnvYnXvB0A==`

RNNoise's BSD license and the Jitsi wrapper's Apache-2.0 license ship as Flutter
assets, are registered in the app's license registry, and remain in this tree.
No runtime download, cloud subscription or API credential is required.
