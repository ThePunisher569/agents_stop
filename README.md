# Field Journal

Field Journal is the Android and web MVP for the **agents_stop** store check-in journey. Find a nearby shop, check in, capture a note or shopfront photo and save a visit without a network connection.

**Demo sync is simulated.** Visits remain in local SQLite storage. Even a successful sync leaves the only copy on this device or browser. Use fictional data when demonstrating the app.

![Field Journal dashboard on the web](docs/web-dashboard.png)

[Mobile dashboard](docs/mobile-dashboard.png) · [Visit history](docs/web-details.png) · [MVP guide for coding agents](AGENTS.md)

## Start the app

Use Flutter 3.50.3 with Dart 3.14.3 or a compatible newer SDK. Run these commands in the folder containing `pubspec.yaml`.

```sh
flutter pub get
flutter devices
flutter run -d chrome --web-port 7357
```

For Android, start an emulator or connect a device with USB debugging enabled. Use the ID listed by `flutter devices`. For example, run `flutter run -d emulator-5554` for an emulator with that ID.

The web database belongs to the browser profile and origin. Use the same scheme, host and port each time. A debug session launched with `flutter run -d chrome` can use a temporary browser profile. For reliable restart and offline testing, use the packaged app in a regular browser profile.

## Try the route

1. The first launch creates seven sample shops with four visits across two days. Today's starting progress is **3 / 7** with **2 pending**.
2. Search for **Kothrud** or select **Pending sync**. On desktop, press `/` to focus search and Escape to clear it.
3. Open **Sharma Kirana & General** to see two visits and a photo. Opening a shop records a check-in. Only saving a visit changes the daily progress.
4. Open an unvisited shop, choose **Log new visit**, select an outcome and enter a note. Attach an optional photo. On web, **Choose file** works when the browser does not offer a camera.
5. After **Draft saved locally** appears, close the form. Reopen it with **Resume draft**. Save and check the history.
6. At **Mehta Daily Needs**, switch to **No signal** and try **Sync visits**. Restore **Online** and retry. **Patel Stationery & Xerox** starts with a simulated 500 failure.
7. The information button beside sync opens the last 20 attempts for that shop. **Reset demo data** asks for confirmation and then deletes all local visits, photos and drafts before restoring the samples.

## How storage and sync work

Android uses `sqflite`. Web uses `sqflite_common_ffi_web` with SQLite WebAssembly, a web worker and IndexedDB. The shipped `web/sqlite3.wasm` and `web/sqflite_sw.js` are required. Regenerate them after a compatible SQLite dependency update with `dart run sqflite_common_ffi_web:setup --force`.

The app keeps one draft per shop. Visit creation and draft deletion share a transaction. The image picker requests a maximum width of 800 pixels, height of 1200 pixels and quality 70 where supported. The app stores bytes in SQLite and loads images as needed.

The online switch controls the simulator independently of the device's network. The in-memory HTTP client processes batches of client UUIDs. It returns 200 roughly 45% of the time, 400 or 422 roughly 30%, and 500 or 503 roughly 25%. Failed attempts keep their records. A retry affects pending visits for that shop, including any corrected note. Already-synced visits are excluded.

Clearing site storage, uninstalling the app, or resetting the demo can erase local data. MVP1 has no server, accounts, live GPS or cross-device backup. Shop distances and addresses are illustrative.

## Build and verify

```sh
flutter analyze
flutter test
flutter build apk --release --split-per-abi
```

Android packages appear in `build/app/outputs/flutter-apk/`. Use the ARM64 package for a typical recent Android phone or the x86_64 package for the matching emulator. These release-mode APKs use the development key for local testing. Configure a private release key before distribution.

### Offline web package

```sh
flutter build web --release --no-web-resources-cdn
dart tool/offline_web.dart
python -m http.server 7360 --bind 127.0.0.1 --directory build/web
```

Visit [the local release](http://127.0.0.1:7360/) online once. Wait for the offline worker to activate, disable the network in browser developer tools and reload. The release step caches the Flutter app, local renderer, fonts and SQLite runtime. SQLite in IndexedDB stores visits independently of the app cache.

For hosting, serve `build/web` over HTTPS with the correct `application/wasm` MIME type. Re-run both build steps for each deployment. Close old tabs before checking a new deployment. Keep the development and release ports separate.

## Demo Screen Recording

[Watch App Demo Recording](./docs/demo_recording.mp4) · 38 seconds, silent MP4

The mobile web walkthrough checks in at Al-Noor Fresh Bakery, resumes a saved draft and logs the order with no signal. After reconnecting, the inspector shows two simulated errors followed by a successful retry. The visit count increases only once.
