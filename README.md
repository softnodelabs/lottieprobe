# LottieProbe

LottieProbe is a local-first Flutter desktop viewer for Lottie JSON (`.json`) and dotLottie (`.lottie`) animations. It uses the pure-Dart `lottie` renderer, so playback does not depend on a WebView, WebAssembly, a CDN, or runtime network access.

## Features

- Native file picker and desktop drag-and-drop.
- dotLottie v1 and v2 manifest support.
- Automatic selection of the declared default animation, with first-animation fallback when no default is declared.
- Packaged image support.
- Play once, continuous loop, and stop/reset controls.
- The last valid animation remains visible when a later file fails.
- Case-insensitive extensions and a 100 MiB file limit.
- macOS security-scoped access for files dragged into the sandboxed release app.

When multiple files are dropped, only the first file is opened.

## Requirements

- Flutter stable with desktop support enabled.
- Xcode for macOS builds.
- Visual Studio with Desktop development with C++ for Windows builds.
- The Flutter Linux desktop toolchain for Linux builds.

## Development

```sh
flutter pub get
flutter analyze
flutter test
flutter run -d macos
```

Use `-d windows` or `-d linux` on the corresponding host.

## Local release packages

Package each desktop target on its native host. With no target argument, the
shared Dart command selects the current operating system:

```sh
dart run tool/package.dart
```

The native wrappers are:

```sh
scripts/package_macos.sh
scripts/package_linux.sh
```

```powershell
.\scripts\package_windows.ps1
```

The commands build release binaries and write only to their platform directory:

- macOS: `dist/macos/LottieProbe.app` and
  `dist/macos/LottieProbe-<version>-macos.dmg`
- Windows: `dist/windows/LottieProbe-<version>-windows.msix`
- Linux: `dist/linux/LottieProbe-<version>-linux-<x64|arm64>.tar.gz`

Packaging is local only; the scripts do not upload or publish files remotely.
There is no cross-compilation, so each wrapper rejects a different host OS.

The macOS application and DMG are unsigned and unnotarized, so Gatekeeper may
warn when they are opened on another Mac. Signing and notarization require an
Apple Developer identity and are outside this local workflow.

The Windows MSIX is signed with the `msix` package's bundled development
certificate. Packaging does not install that certificate into the build
machine's trust store. A test machine must explicitly trust the certificate to
install the package; public distribution requires a separately provisioned,
trusted production certificate.

The Linux archive contains the complete relocatable bundle under a single
`LottieProbe/` directory. Extract the archive without separating its contents,
then launch `./LottieProbe/lottieprobe`. No Snap, DEB, RPM, AppImage, or Flatpak
package is generated.

## Architecture

The application uses a feature-first UI/data split:

- Riverpod providers inject the file service and animation repository.
- `ViewerController` owns immutable application state, load races, errors, and playback commands.
- `AnimationRepository` validates and decodes JSON and dotLottie v1/v2 packages.
- `AnimationCanvas` alone owns Flutter's lifecycle-bound `AnimationController`.
- Small presentation widgets contain no file or archive logic.

Riverpod is used without code generation to keep dependency injection and tests explicit without adding generated model/provider files.

## Previous implementation

The prior Tauri/React application is preserved untouched in `legacy/` for reference. It is not part of the Flutter build.
