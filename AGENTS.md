# Field Journal · MVP1 implementation guide

This is the project version of the field-agent product brief. Use it as context for the current task. Preserve existing local records when changing application behavior. The original IDE prompt and its build order are historical context.

## User and workflow

A field agent needs to record an outcome while standing at a shop, sometimes without connectivity or with one hand free. The agent must be able to tell what was saved and which visits still need attention.

The Flutter application targets **Android and web**. Keep two main routes. A dialog, bottom sheet or photo viewer can appear over either route.

| Area | Behavior to preserve |
| --- | --- |
| Dashboard | Sort by distance in meters. Filter locally by shop name or area. Combine search with All nearby, Visited today or Pending sync. Keep query and scroll position when returning. |
| Check-in | Opening a shop writes its local check-in time. On compact phones, the next-stop action picks the nearest unvisited shop. Only a submitted visit advances the daily count. |
| Shop details | Show owner, address, active check-in, local visit history newest first, photo viewer, sync and inspector. Use a bottom action on phones and a two-pane view on wide screens. |
| Visit form | Display the checked-in shop. Require one of five outcomes. Accept a multiline note and one optional image. Keep a local draft per shop. |
| Recovery | Reopen the draft from the shop. If Android destroys the app during camera capture, use the persisted picker shop ID and restored file to return to the same form with the original check-in. |
| Demo | Seed seven fictional shops and four visits when the database is empty. A confirmed reset replaces all local data. Never reset on startup, day change, sync error or migration. |

## Boundaries

- SQLite holds the authoritative local records. A phone install and each web origin have separate databases.
- Sync uses simulated HTTP responses. A successful response is a demonstration status. It provides no remote copy. Keep that limitation visible in the UI.
- Distance and neighborhood values come from the sample route. GPS, route optimization, user accounts, production authentication, server APIs and multi-device reconciliation are outside MVP1.
- Notes and photos remain local. Do not send them to public test endpoints.

## Source map

| Path | Responsibility |
| --- | --- |
| `lib/main.dart` | Startup, recovery, app lifecycle and local day rollover |
| `lib/core/journal.dart` | Observable dashboard and shop state shared by the two routes |
| `lib/core/database/` | Schema, platform factory, transactional visit writes, draft storage and sync batches |
| `lib/core/models.dart` | Visit states, supported outcomes and typed records |
| `lib/core/network/sync_service.dart` | Mock HTTP transport, response injection, timeout and signal changes |
| `lib/core/seed/mock_data_seeder.dart` | Date-relative fixtures and confirmed reset |
| `lib/core/theme.dart`, `lib/core/widgets/` | Type, color, focus and press feedback, shared status labels and vector artwork |
| `lib/features/` | Dashboard, shop details, inspector, history, photo viewer and entry form |
| `web/`, `tool/` | Web bootstrap, SQLite worker, offline cache packaging and icon generation |

## Data and retry rules

1. Store timestamps as epoch milliseconds. Use local midnight and the next local midnight to determine today's visits.
2. Count distinct shops with visits today. Count pending **visit records** separately. Multiple visits to one shop add one visited shop and may add multiple pending records.
3. Persist each draft by shop ID. Ensure the latest text and selected image survive a burst of edits. Commit the visit and clear its draft in one SQLite transaction. Preserve the draft if insertion fails.
4. Assign a unique client UUID once per submitted visit. Editing a rejected note updates that row. A retry must preserve the UUID, image, outcome and check-in.
5. Claim eligible records for one shop and identify the batch separately. Only finish that batch. Leave any visits added in flight for the next attempt.
6. Suppress concurrent attempts for a shop. A stale in-flight batch becomes eligible for retry after its lease expires. Preserve failure information if the agent loses signal during a retry.
7. Keep schema changes versioned and test migrations against existing records. Keep binary images out of dashboard and history list queries.

| Scenario | Expected result |
| --- | --- |
| Save | Local `saved_offline` row and a confirmation after commit |
| No signal | No new HTTP result. Keep the visit, prior status and retry count. |
| Syncing | Animated status while the batch is in flight |
| 200, about 45% | `synced`, code and sync time recorded |
| 400 or 422, about 30% | `failed`, code recorded, retry count incremented, Edit & retry available |
| 500 or 503, about 25% | `failed`, code recorded, retry count incremented, Retry available |

## Interface decisions

- Follow the Sunlit Field Journal palette in `theme.dart`. Use cream paper, white cards, ink outlines, forest navigation and a darker terracotta for readable white button text. Status always includes text and an icon.
- Use the bundled Space Grotesk, DM Sans and JetBrains Mono fonts. Keep fonts and artwork available offline. Render launcher icons and the sample storefront with `flutter test tool/render_icons.dart` when the design changes.
- Aim for 48 logical pixels or larger for controls. Allow wrapping. Check 320 px, 390 px, 820 px and desktop layouts, text scaling and the keyboard. Above 800 px use two columns when there is room for the selected text size.

## Verification

Run `dart format lib test tool`, `flutter analyze` and `flutter test`. Use real SQLite in storage tests and scripted responses in sync tests. See [README](README.md) for platform commands and release steps.

For work touching storage or either target, exercise the relevant checks.

- Start with a new profile. Expect 3 of 7 shops visited and 2 pending visits.
- Search by neighborhood and change filters. Check in without saving and confirm the daily count is unchanged.
- Select an outcome, enter a note and choose a photo. Wait for draft confirmation. Restart, resume, submit and restart again. Check the photo viewer and ensure only one additional visit exists.
- Disable signal, attempt sync and verify the row remains available. Restore signal. Verify failure, correction, retry and success with deterministic tests.
- Test a packaged web build on localhost or HTTPS. Let the first online load complete. Reload offline using the same browser profile and port.
- Verify reset cancellation keeps local data. Exercise a confirmed reset only with disposable demo data.

## Design references

[ODK Collect](https://docs.getodk.org/collect-forms/) informed the separation between drafts and finalized records. [Flutter’s offline-first guidance](https://docs.flutter.dev/app-architecture/design-patterns/offline-first) informed local writes followed by explicit sync. [Flutter adaptive design](https://docs.flutter.dev/ui/adaptive-responsive/best-practices) and [Android accessibility guidance](https://developer.android.com/guide/topics/ui/accessibility/apps) informed the different input modes, screen layouts and control sizes.
