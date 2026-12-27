# Field Journal

Field Journal is the Android and web MVP for the **agents_stop** store check-in journey. Find a nearby shop, check in, capture a note or shopfront photo and save a visit without a network connection. Build a basket across multiple stores and keep a local record of mock payments.

**Sync and payments are simulated.** No funds are transferred. Visits remain in local SQLite storage. Even a successful sync leaves the only copy on this device or browser. Use fictional data when demonstrating the app.

![Field Journal dashboard on the web](docs/web-dashboard.png)

[Mobile dashboard](docs/mobile-dashboard.png) · [Visit history](docs/web-details.png) · [Store products](docs/web-products.png) · [Dark basket](docs/dark-basket.png) · [MVP guide for coding agents](AGENTS.md)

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
3. Choose **Sharma Kirana & General** and confirm **Check in** to see two visits and a photo. Back leaves the store active. Choose **Resume** to return with the original check-in time. Only saving a visit changes the daily progress.
4. Select an unvisited shop, confirm **Check out & switch**, choose **Log new visit**, select an outcome and enter a note. Attach an optional photo. On web, **Choose file** works when the browser does not offer a camera.
5. Pause for 700 ms to save the note and see **Draft saved locally**. Closing the form, submitting, opening the camera or leaving the app also triggers a save. Reopen it with **Resume draft**. Save and check the history.
6. At **Mehta Daily Needs**, switch to **No signal** and try **Sync visits**. Restore **Online** and retry. **Patel Stationery & Xerox** starts with a simulated 500 failure.
7. The information button beside sync opens the last 20 attempts for that shop. **Reset demo data** asks for confirmation and then deletes all local visits, photos, drafts, check-ins, basket items and mock payments before restoring the samples. The appearance setting is preserved.

## Sync the whole route

Select **N pending sync** on the route card. It starts a demo sync across the entire local database, including stores hidden by search or filters. The **Pending sync** filter below the card still filters the list. **Sync visits** inside a store only processes submitted visits for that store.

- The count includes pending visits, store changes, agent profiles, store contacts, check-ins, checkouts, basket changes and mock receipts. Repeated changes to one record count once, including checking in and out before syncing. Drafts and preferences remain local.
- Each store gets a separate simulated response. Cross-store data such as agent profiles and receipts is grouped under **Shared records**. Partial failures show the [results for each group](docs/dashboard-sync.png) on web and [a results sheet on Android](docs/android-sync.png). **Retry pending** skips records that already succeeded.
- Switch the signal indicator off to test offline behavior. Interrupted requests leave the data ready to retry. Changes made during a request stay pending for the next sync.

## Try the basket

1. From a checked-in store, choose **Products** and add an item. Use **Check out** and confirm. Your basket and any draft stay on this device.
2. Check in to a second store and add another product. The header basket shows the total number of units. Open it from either screen. Use the quantity controls or trash icon to edit items under each store.
3. Choose **Basket checkout**. Review the store subtotals and total in rupees. Select **Cash**, **UPI** or **Card** and confirm the mock payment. Cancel leaves the basket unchanged.
4. [**Payment log**](docs/mock-receipt.png) shows itemized receipts. Confirming clears the basket without ending a store check-in. Receipts, drafts, basket items and the active check-in survive a restart in the same browser profile or installation.

[Android store details](docs/android-shop.png) · [Android payment confirmation](docs/android-payment.png)

The demo has one active local agent per installation. Store owners are the initial staff contacts. Each store has four sample products with illustrative prices. The moon and sun buttons switch between dark and light mode. The app follows the system until you make a choice.

Upgrading preserves local data and queues previously untracked check-ins, basket items and receipts. Old visit timestamps alone do not create active check-ins.

## How storage and sync work

Android uses `sqflite`. Web uses `sqflite_common_ffi_web` with SQLite WebAssembly, a web worker and IndexedDB. The shipped `web/sqlite3.wasm` and `web/sqflite_sw.js` are required. Regenerate them after a compatible SQLite dependency update with `dart run sqflite_common_ffi_web:setup --force`.

The app keeps one draft per shop. Visit creation and draft deletion share a transaction. The image picker requests a maximum width of 800 pixels, height of 1200 pixels and quality 70 where supported. The app stores bytes in SQLite and loads images as needed.

The online switch controls the simulator independently of the device's network. Each simulated HTTP request has a 95% chance of success (200), a 2% chance of a client error (400 or 422) and a 3% chance of a server error (500 or 503). The same rates apply to dashboard sync, individual shops and retries. Failed attempts keep their records. The individual retry covers pending visits for the selected shop, including any corrected note. Already-synced visits are excluded.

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

## Earlier visit workflow recording

[Watch App Demo Recording](./docs/demo_recording.mp4) · 38 seconds, silent MP4

This recording predates checkout, basket and theme controls. The mobile web walkthrough checks in at Al-Noor Fresh Bakery, resumes a saved draft and logs the order with no signal. After reconnecting, the inspector shows two simulated errors followed by a successful retry. The visit count increases only once.
