# LottieProbe

LottieProbe is a local-first desktop viewer for [Lottie](https://airbnb.io/lottie/) animations. Open Lottie JSON (`.json`) and dotLottie (`.lottie`) files, inspect them offline, and control playback without a WebView, WebAssembly, a CDN, or runtime network access.

Built with Flutter for macOS, Windows, and Linux.

> [!NOTE]
> LottieProbe is currently distributed as source. Prebuilt public downloads are not available yet, but you can run the app or create a local release package using the instructions below.

## Features

- Open animations with the native file picker or desktop drag-and-drop.
- Read Lottie JSON and dotLottie v1/v2 packages.
- Select the declared default dotLottie animation, with a first-animation fallback.
- Render packaged images with the pure-Dart `lottie` renderer.
- Play once, loop continuously, or stop and reset playback.
- Keep the last valid animation visible if a later file cannot be loaded.
- Accept case-insensitive file extensions up to 100 MiB.
- Access dragged files correctly from the sandboxed macOS release app.

When multiple files are dropped together, LottieProbe opens the first file only.

## Requirements

Install the [Flutter stable SDK](https://docs.flutter.dev/get-started/install) and enable desktop support. You will also need the native toolchain for your platform:

| Platform | Toolchain |
| --- | --- |
| macOS | Xcode |
| Windows | Visual Studio with **Desktop development with C++** |
| Linux | The [Flutter Linux desktop dependencies](https://docs.flutter.dev/platform-integration/linux/building) |

## Quick start

Clone the repository, then install dependencies and verify the project:

```sh
flutter pub get
flutter analyze
flutter test
```

Run LottieProbe on your current platform:

```sh
flutter run -d macos
```

Replace `macos` with `windows` or `linux` on the corresponding host.

## Using LottieProbe

1. Launch the app.
2. Choose a `.json` or `.lottie` file with the file picker, or drag it onto the window.
3. Use the playback controls to play once, loop, or stop and reset the animation.

Files stay on your machine. Animation loading and playback do not require network access.

## Local release packages

Release packages must be created on their target operating system; cross-compilation is not supported. The shared Dart command detects the current host:

```sh
dart run tool/package.dart
```

You can also use the native wrapper for your platform:

```sh
scripts/package_macos.sh
scripts/package_linux.sh
```

```powershell
.\scripts\package_windows.ps1
```

Packages are written beneath `dist/` and are never uploaded automatically:

| Platform | Output |
| --- | --- |
| macOS | `dist/macos/LottieProbe.app` and `dist/macos/LottieProbe-<version>-macos.dmg` |
| Windows | `dist/windows/LottieProbe-<version>-windows.msix` |
| Linux | `dist/linux/LottieProbe-<version>-linux-<x64\|arm64>.tar.gz` |

### Distribution notes

- **macOS:** The app and DMG are unsigned and unnotarized. Gatekeeper may warn when they are opened on another Mac. Public distribution requires an Apple Developer identity, signing, and notarization.
- **Windows:** The MSIX uses the `msix` package's bundled development certificate. A test machine must explicitly trust it; public distribution requires a separately provisioned trusted certificate.
- **Linux:** The archive contains a complete relocatable bundle under `LottieProbe/`. Keep its contents together and launch `./LottieProbe/lottieprobe`. The packaging workflow does not produce Snap, DEB, RPM, AppImage, or Flatpak packages.

## Architecture

LottieProbe uses a feature-first UI/data split:

- Riverpod providers inject the file service and animation repository.
- `ViewerController` owns immutable app state, load races, errors, and playback commands.
- `AnimationRepository` validates and decodes JSON and dotLottie v1/v2 packages.
- `AnimationCanvas` owns Flutter's lifecycle-bound `AnimationController`.
- Presentation widgets contain no file or archive logic.

Riverpod is used without code generation, keeping dependency injection and tests explicit without adding generated provider or model files.

## Contributing

Issues and pull requests are welcome. Before opening a pull request, run:

```sh
flutter analyze
flutter test
```

Desktop behavior and release packaging should be verified on the affected native platform.

## License

LottieProbe is available under the [MIT License](LICENSE).
