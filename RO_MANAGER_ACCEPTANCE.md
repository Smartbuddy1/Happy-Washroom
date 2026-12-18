# RO Manager mobile acceptance

The Android app was reviewed against the RO Manager navigation, QR registration form and API controllers in the accompanying web and backend projects. This review covers the mobile client. Production rollout still requires an assigned staging account, device acceptance and release signing.

| RO Manager workflow | What the Android app supports | Evidence and limits |
| --- | --- | --- |
| Account and saved session | RO Manager sign-in, session renewal, sign-out and offline reopening after a successful sign-in | HTTP fixture tests exercise expiry, permission denial, concurrent renewal and disconnected starts. A staging manager must verify current outlet assignment and reassignment. |
| Outlet dashboard and machines | Outlet footfall, recent feedback and alerts, machine search, machine detail and a water history chart | Widget tests with a test-only session open a machine on a 320 × 568 display. Water can arrive as a percentage or as a named state. |
| Sensor readings and thresholds | Machine detail opens sensor readings and configured alert thresholds. | The small-screen navigation test covers access to readings and removal of Hardware diagnosis. |
| QR assignment | Live camera, photo, gallery and typed IDs enter the same server-verified flow. Confirmation sends the verified machine to the signed-in manager’s RO. | Parser tests cover printed URLs, JSON, token links and labelled IDs. A widget test exercises registration against a fixture. First-use and duplicate scans of a provisioned staging manual still require physical-device acceptance. |
| Alerts and notifications | Active events, history, alert details, offline views, notification permission, severity selection and notification centre | Tests cover deduplication, escalation and resolution. Android background delivery depends on connectivity and device scheduling. |
| Analytics and reports | Outlet and machine filters, date windows, visits, water, temperature, humidity, VOC, ammonia, hydrogen sulfide, smoke, alerts and visitor rating. Reports include daily trends, rankings and PDF export. | Tests cover weighted results, business-day boundaries, four viewport sizes and multipage PDF generation. Results at an API collection limit display a coverage note. Gas figures follow the values supplied by the reporting API. |
| Visit timeline and feedback | Individual visits, machine/date filters, feedback ratings, reasons, comments and PDF export | Widget tests cover visit filtering and feedback field mapping. Visit timeline reads the latest 500 events. Feedback is limited to the latest 200 outlet responses. |
| Appearance | System theme and six selectable palettes | Widget tests verify theme persistence. Physical-device accessibility, camera, and battery-saver behavior still need field testing. |

## Release handoff

### Local Motorola check, 7 December 2026

The Motorola Edge 50 Fusion ran version 1.0.0 with the ARM64 Flutter engine. The forwarded local API returned HTTP 200 for health and HTTP 401 for signed-out machines, sensor reports and alerts. In the unlocked live session, the mobile roster matched all six assigned machine IDs in the local backend and the dashboard matched its zero visits for the day. After removing only the app's API port forwarding and cold-starting the app, the saved outlet, six-machine count and offline indicator appeared. Forwarding was restored. Android Downloads saved a live alert-history PDF and its PDF header was verified. Physical QR assignment, locked-screen delivery of a new test alert and a numerical comparison of the exported analytics remain open.

On 2 December 2026 the mobile analyzer passed and all 25 automated tests passed. The debug APK was installed on the Android API 37 emulator. In the demo outlet the seven-day dashboard showed 759 visits. Saving through the Android Downloads picker produced a four-page PDF. Readback confirmed the outlet, visit total, four gas trends and daily table. [Open the exported report](../design/SmartBuddy-RO-review-20261202.pdf).

Subsequent historical usage check on the Motorola: for 16 November 2026 the live outlet dashboard and backend both showed three visits, all on SBE20001. The exported one-page PDF was read back from Android Downloads and contained the same date, machine and total.

Use the Android Studio and release instructions in [README.md](README.md). Before rollout, verify an assigned staging manager against known outlet totals, scan one unused staging QR twice, export a report on the target phone, and confirm notification delivery after reconnecting. Build the signed bundle with the deployed HTTPS API base, the registered application ID and the owner's upload key.

The local backend health endpoint returned HTTP 200. This run had an emulator and no attached physical handset or assigned staging login. The release bundle build stopped when Windows Application Control blocked the Flutter ARM64 release compiler (`gen_snapshot.exe`). An approved build environment is needed to verify the bundle. This checkout has no Android upload-key configuration. Gradle also reported a forward-compatibility warning about the Android WorkManager plugin's Kotlin integration.

## Pre-submission check, 8 December 2026

The Android app now requires a backend-authenticated manager. An upgrade rejects a saved preview session. Sample outlet data lives under test/. Flutter analysis was clean and all 29 tests passed. The local API reported database ready and MQTT disconnected. The HTTPS health request to the host in the web production configuration timed out from this workstation. Release compilation on this workstation was blocked by Windows Application Control for Flutter gen_snapshot and font-subset. A signed Play bundle, confirmed public API and policy URLs, review access and a production device test are pending.
