# Mikhael Events · Private Google Sheets export

The source is the **(default)** Cloud Firestore database in **mikheal-events**, Google Cloud project number **416939694015**. The spelling and number come from the app's Android configuration. The destination is a private Google spreadsheet owned by the account running the script.

The script reads Firestore and writes four tabs. It never imports edits from Sheets or writes to Firestore. The business data and authorization stay outside Flutter. The app continues to use Isar and Firestore as before.

## 1. Prepare the authorized Google account

1. Sign in on a trusted computer as the Google account that will own the spreadsheet, Apps Script project and scheduled trigger. Keep both files private. A billing app email/password account alone does not grant Google Cloud access.
2. In [Google Cloud IAM](https://console.cloud.google.com/iam-admin/iam?project=mikheal-events), confirm the account has Firestore read access. **Cloud Datastore Viewer** (`roles/datastore.viewer`) is sufficient for reading this project. An existing account with equivalent access needs no additional grant. The script uses the executing user's Google OAuth token. It needs no Firebase password, service account key, API key or change to the mobile app's Firestore rules. [Firestore REST authorization](https://firebase.google.com/docs/firestore/use-rest-api) and [IAM permissions](https://docs.cloud.google.com/firestore/native/docs/security/iam) describe how this works.
3. In [APIs & Services](https://console.cloud.google.com/apis/library?project=mikheal-events), enable **Cloud Firestore API**, **Google Sheets API** and **Google Drive API**. The Drive request checks ownership and sharing metadata. If you use a separate standard Cloud project for Apps Script, enable these APIs there as well. Keep Firestore read access on the source project.
4. In [Firestore indexes](https://console.firebase.google.com/project/mikheal-events/firestore/indexes), verify the **single-field** index for the `payments` collection group, field `updatedAt`, ascending, scope **Collection group**. Wait for it to finish building. The app's `firestore.indexes.json` already declares it. If deployment is needed, review the file and run `firebase deploy --only firestore:indexes --project mikheal-events` from the app root on an authorized machine. Keep the default ascending collection indexes for `bills.updatedAt` and `customers.updatedAt`.
5. The account setting up the Cloud project must also have permission to enable APIs and link Apps Script. If needed, ask the Cloud administrator to perform that setup. The scheduled reader does not need database write permissions.

## 2. Create the destination and script

1. Open [a new spreadsheet](https://sheets.new) in **My Drive** outside any shared folder or shared drive. Name it **Mikhael Events Billing**. Open **Share**, set **General access** to **Restricted**, and confirm only your account appears. Do not publish the spreadsheet to the web. Leave the single default tab blank.
2. Copy only the ID between `/d/` and `/edit` in the spreadsheet URL. Do not use the tab's numeric `gid`.
3. Open [Apps Script](https://script.google.com/home) and click **New project**. Name the standalone project **Mikhael Events Sheets Sync**. In **Project Settings**, enable **Show “appsscript.json” manifest file in editor**. Keep this script private.
4. In **Project Settings → Google Cloud Platform (GCP) Project → Change project**, enter **416939694015** and click **Set project**. If prompted, configure [Google Auth Platform](https://console.cloud.google.com/auth/overview?project=mikheal-events) for this project. Use the existing consent configuration if available. Otherwise enter the required app name, support email and developer contact, select the appropriate audience, and add the executing account under **Audience → Test users** when using external testing. Add the five manifest scopes under **Data Access** if required. For a shared production Cloud project, coordinate consent changes with its administrator. [Linking a standard Cloud project](https://developers.google.com/apps-script/guides/cloud-platform-projects).
5. In **Editor**, replace the entire contents of `Code.gs` and `appsscript.json` with the two supplied files. Save both. Do not deploy a web app or add a public endpoint.
6. In **Project Settings → Script Properties**, click **Add script property**. Enter `SHEET_ID` as the name and paste the ID from step 2 as the value. Click **Save script properties**. The source project is fixed in Code.gs. No `PROJECT_ID` property is needed. If upgrading from the earlier script, remove a stale `PROJECT_ID` or set it to `mikheal-events`.
7. For an upgrade, first stop old triggers in any other script projects or accounts writing to the same file. Keep a private backup. Existing original headers are supported and the new columns are appended. Unrecognized headers and duplicate keys stop the export without deleting data. Do not run multiple copies of this integration against one spreadsheet.

## 3. Authorize and schedule

1. In **Editor**, choose **initialSync** in the function dropdown and click **Run**. At **Review permissions**, choose the authorized owner account, verify the script name and requested permissions, and click **Allow**. If Google only completed authorization, click **Run** once more. Check the execution log.
2. The script reuses the blank first tab and creates **Bills**, **Bill Items**, **Payments** and **Customers**. It leaves unrelated existing tabs alone. `initialSync` resets only this destination's checkpoints. Existing rows are updated by ID, and new rows are added. A run pauses between pages after about four minutes. If the log says **catching up**, continue with **incrementalSync**, or let the scheduled runs finish. Do not keep restarting initialSync.
3. Select **installTrigger** and click **Run** once with the same account. Approve any additional permission request. Open **Triggers** (clock icon) and confirm one time-driven trigger for **incrementalSync**, **Minutes timer**, **Every 5 minutes**. Do not create a second trigger manually. Running installTrigger again replaces that owner's old export triggers, including the earlier syncBilling trigger. Unrelated triggers stay in place. [Installable triggers](https://developers.google.com/apps-script/guides/triggers/installable) run under their creator's account. The [five-minute timer](https://developers.google.com/apps-script/reference/script/clock-trigger-builder) is periodic and may start slightly late.
4. Run **syncStatus** to print the latest state, UTC timestamp, counts and trigger count. Open **Executions** after five minutes and verify a successful time-driven run. A zero count means no new documents for that collection. Run **incrementalSync** any time to catch up manually. Run **removeTrigger** to pause scheduling. It leaves rows and checkpoints intact.
5. For unattended operation, account for [Google's OAuth token expiry rules](https://developers.google.com/identity/protocols/oauth2). External projects in Testing can lose authorization after seven days. Use an eligible internal audience or complete the appropriate production and verification steps for your account. If permission expires, run incrementalSync manually, reauthorize and check Triggers.

### What the five permissions do

| OAuth scope suffix after https://www.googleapis.com/auth/ | Use |
| --- | --- |
| datastore | Firestore REST queries under Google Cloud IAM. The script calls only runQuery. |
| spreadsheets | Create and maintain tabs and write literal values through the Sheets API. |
| drive.metadata.readonly | Verify the file is a private, owner-controlled spreadsheet in My Drive before each run. |
| script.external_request | Call Google REST endpoints with the executing account's temporary OAuth token. |
| script.scriptapp | Inspect, create and remove this project's scheduled triggers. |

## 4. Field mapping and reconciliation

All amounts and rates are numeric **integer paise**. Divide by 100 for rupees. Keep the four tabs machine-managed. Put any formulas or reports in a separate private tab. The business dates are ISO date strings, timestamps are UTC strings and phone numbers stay text. The [Sheets API](https://developers.google.com/workspace/sheets/api/reference/rest/v4/spreadsheets.values/batchUpdate) writes RAW values so names beginning with equals signs stay literal.

| Tab | Source and key | Exported columns in order |
| --- | --- | --- |
| Bills | `bills/{billId}` keyed by bill document ID | id, number, date, event, customerId, name, total, discount, received, due, status, cancelled, updatedAt, phone, method, subtotal, lastPaymentId, createdAt, version |
| Bill Items | Embedded `bills/{billId}.lines[]` keyed by bill ID plus colon and zero-based position | id, billId, name, qty, rate, amount, cancelled, removed, itemId, unit, lineNumber, updatedAt |
| Payments | `bills/{billId}/payments/{paymentId}` keyed by both path IDs | id, billId, date, amount, method, admin, updatedAt, createdAt, cancelled, version |
| Customers | `customers/{customerId}` keyed by document ID | id, name, phone, archived, updatedAt, createdAt, version |

- Bill names, phone numbers, rates and item names are snapshots. A one-time item may have a blank itemId. Duplicate catalogue items remain separate. The schema has no persistent line ID. Moving a line updates the corresponding position. Shortening a bill clears obsolete line values and marks those rows removed. Reusing a position clears that marker.
- Subtotal is the sum of qty × rate. Total, discount, received, due and payment status come from the bill. A payment's method and admin UID come from its own record. The app already records an advance as a payment. Do not add the advance or received to the sum of payments a second time.
- Cancellation preserves the original amounts, status and payment history. Filter **cancelled = FALSE** for active rows in Bills, Bill Items and Payments, and also **removed = FALSE** for Bill Items. Blank payment cancellation flags mean the parent has not been exported yet. The next parent pass fills the flag. Archived customers remain marked. Cancellation alone is not a refund.
- Private notes, payment references, note labels, local drafts and the item catalogue are excluded. The exported payment admin field is the Firebase UID. Do not share the spreadsheet.
- The app persists server timestamps in `updatedAt`. Every exported document must have this field and every external edit must advance it. The ordered query omits documents without a timestamp. The app uses cancellation and archival. Hard deletions do not produce a query result. To remove stale history after a hard deletion, use a new private spreadsheet and run initialSync.
- The integration writes no sync status back to Firestore. Check Apps Script Executions or syncStatus. The Flutter Settings line that reads `settings/sheets` can remain unconfigured or display an old value.

## 5. Verify and troubleshoot

1. Compare a known bill and its lines with the app. For a ₹3,500 bill with ₹1,000 received, expect total 350000, received 100000 and due 250000. After a ₹500 payment, the **same** bill row should show received 150000 and due 200000. Confirm the new payment appears once after two incremental runs.
2. Test edits, shortened line lists and cancellation on authorized test data. Confirm cancellation propagates even when payment documents are unchanged. Compare only after the app's pending Firestore changes have synced.
3. The script saves independent [Firestore query cursors](https://docs.cloud.google.com/firestore/docs/reference/rest/v1/projects.databases.documents/runQuery) by timestamp and full document name after each successful page of up to 100 documents. This handles equal timestamps. The script lock prevents overlapping runs. Retrying a partially written page targets the same keys. Network errors and transient REST failures use up to five attempts with exponential backoff and jitter. A failed page resumes on the next trigger. Apps Script service errors are retried on the next run. Logs omit tokens and record contents.
4. **401 or 403** — verify the running account, OAuth consent, enabled APIs, project IAM and spreadsheet ownership. **400** — check the payments collection-group index and date field types. **429** — review [Apps Script quotas](https://developers.google.com/apps-script/guides/services/quotas) and Sheets API quotas. **Export blocked** — check file ownership, sharing, trash and shared-drive location. Sharing an existing file can expose earlier rows. The guard stops future exports and does not revoke existing access.
5. **Header or duplicate-key error** — stop the trigger, preserve a private backup, restore the expected headers and unique IDs or start with a fresh private spreadsheet. Do not edit rows or sort the underlying data while the exporter is running. A manual edit to an unchanged row may persist until the next initialSync. Avoid deleting the script's checkpoint properties.
