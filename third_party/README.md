# Third-party patched packages

## `flutter_inappwebview_android` 1.1.3

Vendored copy of the Android implementation of `flutter_inappwebview` 6.1.5
(Apache-2.0, see `flutter_inappwebview_android/LICENSE`), patched only to build
with Android Gradle Plugin 9.1+:

- `android/build.gradle`: `proguard-android.txt` → `proguard-android-optimize.txt`
  (`getDefaultProguardFile('proguard-android.txt')` is rejected by AGP 9).

`pubspec.yaml` overrides `flutter_inappwebview_android` to this path. Remove the
override and this directory when upstream publishes a release compatible with
AGP 9, or switch back to `flutter_inappwebview` 6.2.x once its Linux dependency
policy is compatible with the project (D-10).
