# Publishing `package:highs`

Releases are published automatically via GitHub Actions when a version tag
(`v*`) is pushed.

## Release Steps

### 1. Prepare the Release Commit

1. In `pubspec.yaml`, remove the `-wip` suffix from `version:` (e.g.,
   `1.1.0-wip` -> `1.1.0`).
2. In `CHANGELOG.md`, update the top heading to match the release version (e.g.,
   `## 1.1.0`).
3. Commit and push the changes to `main`.

### 2. Tag and Push to Trigger Publishing

Create and push a git tag matching `v<version>`:

```sh
git tag v1.1.0
git push origin v1.1.0
```

Pushing the tag triggers `.github/workflows/ci.yaml`, which automatically:
1. Runs formatting, static analysis, `ffigen` binding verification, and
   generated options/info verification (`analyze` job).
2. Builds and tests prebuilt native HiGHS libraries across Linux, Android,
   macOS, iOS, and Windows (`build` job).
3. Collects all prebuilt binaries into `prebuilt/`, runs `dart test` against
   the bundled binaries, and verifies the package with
   `dart pub publish --dry-run` (`verify` job).
4. On `v*` tags, collects all prebuilt binaries into `prebuilt/` and publishes
   to pub.dev with `dart pub publish --force` (`publish` job).

## Updating HiGHS

To update the vendored HiGHS release in `third_party/highs/`:

1. Update `highsReleaseUrl` in `tool/update_source.dart` to the target upstream
   release archive.
2. Review `third_party/patches/*.patch` and drop any patches that have been
   fixed upstream (or rebase remaining patches if needed).
3. Download the pruned source tree (which automatically applies any remaining
   patches) and regenerate `lib/src/options.g.dart` and `lib/src/info.g.dart`:

```sh
dart run tool/update_source.dart
```

4. Regenerate the C API FFI bindings in `lib/src/highs_bindings.g.dart`:

```sh
dart run tool/ffigen.dart
```

5. Run `dart format .`, `dart analyze --fatal-infos`, and `dart test` to verify
   the update.
