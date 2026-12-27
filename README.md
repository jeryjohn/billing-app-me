# Angel Billing

Android billing for Angel Travels & Mikhael Events, Cherupuzha, 8590896970. Flutter 3.44.6 and Dart 3.12.2 were used for development. Work from /Users/jerinjohn/BuildLab/bill_app_me.

The Android app `in.cherupuzha.angelbilling` uses Firebase project **Mikhael Events** (`mikheal-events`). The local Mac project uses the supplied `android/app/google-services.json` through the Google Services Gradle plugin. The app loads native Firebase options at startup. No CLI login is required to run this configuration.

The JSON file is excluded from source control. Restore it to the same location on a new checkout, then fully rebuild the app. Hot reload cannot update Android resources.

## Optional FlutterFire configuration

On a trusted computer with the full project checkout, Flutter, Python 3, Firebase CLI and FlutterFire CLI on PATH, run these commands from the project root.

    firebase login
    python3 tool/configure_firebase.py

The script checks firebase projects:list for one exact display-name match. It uses FlutterFire CLI to replace the bootstrap lib/firebase_options.dart, verifies the Android client in.cherupuzha.angelbilling and downloads android/app/google-services.json. It runs analysis and a debug build. Copy both generated files back to the same paths on the development Mac if using another computer. The native Android configuration can also be added manually if the CLI is unavailable. Keep service account files and private credentials out of the app.

## Firebase Console and deployment

1. Enable Email/Password authentication. Keep end-user account creation disabled. Every password account can read, overwrite and delete every Firestore document, including payment history. Create accounts manually in Authentication and disable access there. No role documents or custom claims are required.
2. Ensure the default Firestore database exists. Deploy the rules and indexes from an authorized machine using `firebase deploy --only firestore:rules,firestore:indexes --project mikheal-events`, or publish firestore.rules in the Console and apply firestore.indexes.json. The script does not deploy them automatically. Enable Crashlytics for the Android app.
3. Launch the rebuilt app. Test valid and invalid sign-in, restart while signed in, logout, password reset, and read/write access with approved accounts. Confirm client registration is blocked. Verify pending writes survive a restart and receive a bill number after reconnection. A first online check is required on each cold start. An authorized session can continue using Isar during connectivity interruptions.
4. Configure android/key.properties with storeFile, storePassword, keyAlias and keyPassword, one key=value per line. Use an absolute path to a protected keystore. Never commit signing credentials. Run flutter build appbundle --release. Without key.properties the release artifact is unsigned. No production keys are included.

## Google Sheets

Use a new owner-controlled Google spreadsheet and a standalone Apps Script project. Copy sheets/Code.gs and sheets/appsscript.json, link a Google Cloud project with the Firestore API enabled, and give the script owner Firestore read access plus permission to write settings/sheets and edit the spreadsheet. Add PROJECT_ID and SHEET_ID to script properties. Run install once under the owner's account and approve the requested scopes. There is no public web endpoint or credential in Flutter.

The trigger runs every 15 minutes. Bills, Bill Items, Payments and Customers use stable row keys. Amounts and rates are integer paise. Changed rows overwrite their earlier values. Removed line positions have removed=true. Cancelled bills retain history. Exclude them from revenue reports. Each run processes up to 50 documents per collection. Check Settings and Apps Script executions for status. For a full rebuild use a fresh sheet ID. Protect the spreadsheet from unintended access. No internal notes or payment references are exported.

## Design and data decisions

The Figma bill book doubles as the dashboard. Four persistent tabs surround New bill, with a left-aligned hamburger menu button across all main headers. The menu opens customers, settings and accounts. The brief supplies the business identity and admin-only access. Auth, conflict, empty, draft and configuration screens extend the supplied six views and drawer. A private note is visible to all active business admins and supports a follow-up date, a Cupertino AM/PM time picker, and an optional local notification toggle (`flutter_local_notifications` + `timezone`, with Android core library desugaring and `POST_NOTIFICATIONS` permission).

main.dart delegates to main_base.dart. Session and welcome screens live under features/auth. The UI uses Provider and nested AutoRoute navigators. Feature widgets share app.dart as a Dart library. Database records are versioned JSON in Isar Community. The first schema is version 1. Regenerate after schema changes with dart run build_runner build. Preserve field names or migrate old payloads before enabling later versions.

The editor persists one new draft and a separate edit/copy draft per bill. Quantities are whole units and discounts are fixed rupee amounts. Rates use integer paise. Advances and additional payments live in the payment subcollection. Firestore transactions assign final numbers, update the counter, store operation receipts and recheck balances. Keep operation receipts for retry safety. One pending change per record is allowed. Sharing waits for server confirmation. Resolve conflicts in Settings by checking local details before reloading server data and reapplying changes. Cancellation does not refund payments.

Business settings include the prefix and comma-separated units and categories. Status colours (`PaidColor`, `PendingColor`, `PartialColor`) are selected via the in-app colour picker (preset swatches and RGB sliders) and stored as six hexadecimal digits. Receipts use current business branding. PDF pages contain rasterized Flutter text to preserve Malayalam shaping. Text is not searchable. WhatsApp is an option in the system share sheet where installed. Saving PDF uses Android's document picker.

## Verification

    flutter analyze
    flutter test
    node verification/sheets.cjs

Full persistence and widget tests need the native Isar library. On the development Mac run

    flutter test --dart-define=ISAR_LIBRARY=$HOME/.pub-cache/hosted/pub.dev/isar_community_flutter_libs-3.4.1/macos/libisar.dylib

For isolated Firestore testing install firebase, @firebase/rules-unit-testing and firebase-tools in a disposable folder alongside a copy of verification/rules.mjs, verification/verify-auth.cjs, firebase.json and the Firestore rules and indexes. Run

    npx firebase emulators:exec --only firestore --project demo-angel "node rules.mjs"

To exercise login, password reset, session restoration and Firestore operations, use the disposable test folder with the Auth emulator on 127.0.0.1 port 9197 and Firestore on port 8765. Run node verify-auth.cjs against those emulators. This checks the Firebase JS SDK with test storage. It does not exercise Android device storage.

The rules test clears the demo emulator database. Never point it at real data. The Sheets harness uses in-memory mocks. Simulated tests do not verify live Google authorization, physical printers, device performance, or release signing.

# billing-app-me
