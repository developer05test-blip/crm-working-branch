# SellXpert – Work Summary (brief)

Flutter app: `sellxpert_flutter/` (Riverpod + go_router + dio). Source of truth for features and
APIs is the React Native app in `crm/`. Changes marked `JJ20261023` in code are from the latest
round of edits.

## 1. React Native app (`crm/`) fixes

| Topic | What was done |
|---|---|
| Splash after a call | `Splash.js` skips the 2 s wait when Android restores the app from Recents; `MainActivity.java` also treats "launched from history" as a restore. (These edits were lost once from the working tree and re-applied.) |
| Add Follow-up status | Inquiry status id/code is resolved again when the status list arrives late. |
| Loader on close | Leaving Add Follow-up without saving (back / swipe) sets `skipRefresh`, so lead, visit and follow-up lists don't reload. |
| Limits | Android can still kill a background process; no keep-alive service was added. |

## 2. Flutter app – what exists

**Setup**: login (company URL + email + password, *Remember me*; URL hidden on client flavours), splash, session in
`shared_preferences`, per-flavour logo and colour theme (default SellXpert navy / sky blue / red), safe-area fix for
the Android nav bar, release APK build (`flutter build apk --release`, signed with the debug key).

**Navigation**: bottom bar (Home, Leads, Visits, Follow-ups, Inventory) and a side drawer.

| Module | Features |
|---|---|
| Dashboard | Banner slider, last sync, Today's Agenda / Pending Tasks (See more, Lead/Visit breakdown, status → follow-ups), Fresh Leads, Projects, Bookings, Downline switch, notifications bell, global search, profile menu (My Profile, Attendance, Assign Lead, Company Selection, Logout) |
| Leads | Tabs All / Fresh / Today visit / Pending visit / Closed, status chips, filters, call / SMS / WhatsApp, follow-up, history, detail, 3-step add/edit, delete, assign, create site visit, re-open closed lead |
| Site Visits | Visit / All visit, same card, detail, form, filters |
| Follow-ups | Lead/Visit toggle, Pending / Today / All, RN-style card, status chips, filters, Add Follow-up, history |
| Customers | List, search, filters, detail, add/edit (with country codes), delete |
| Associates | List, active/inactive, filters, detail, activate/deactivate, delete, 3-step add/edit (personal, nominee, documents) |
| Bookings | RN-style list (Pending + Booked by default, other statuses via filter), filters, detail, payments, add payment, receipt link, add booking (3 steps), approve / reject |
| Projects | List, detail (gallery, brochure, map, share, bank/address/amenities, inventory, notes), resale "open projects" |
| Inventory | Type → project → units grid, filters (status, facing, building, floor, size), unit detail |
| Attendance | Punch in/out with location, list, status and date filters |
| Expense | List, total, detail, add/edit, delete, print link, balance check |

## 3. Flavours (per-client builds)

One Android flavour per client, like the RN app's `productFlavors`. Config comes from
`env/<flavour>.json` (Flutter counterpart of RN's `.env.<flavour>`), read in `lib/flavor.dart`.

| What | Where |
|---|---|
| Flavours | `sellxpert` (generic) and `ssr`, `aadharprime`, `gbg`, `realmaker`, `ppw`, `impl`, `grahvirasat`, `soodone`, `rajdhara`, `dreamplus`, `ipm`, `ykr`, `pancholi`, `shivardhan`, `suryax`, `bhumesh` |
| Not added | `svr`, `swasthik`, `sag`, `dbg` |
| Android id, flavour block | `android/app/build.gradle.kts` (`productFlavors`, ids copied from RN) |
| App name + launcher icons | `android/app/src/<flavour>/res/` (copied from RN) |
| Logo | `assets/flavors/<flavour>/` (only bundled in that flavour, set in `pubspec.yaml`) |
| Env keys | `FLAVOR`, `APP_NAME`, `DEFAULT_DOMAIN`, `LOGO_ASSET`, `ICON_ASSET`, `LOGO_SQUARE`, `PRIMARY_COLOR`, `SECONDARY_COLOR`, `INK_COLOR`, `ACCENT_COLOR`, `NAVY_COLOR` |

- **Company URL**: if `DEFAULT_DOMAIN` is set (client flavours) the login field is hidden and that URL is used for login, guest login and forgot password. Only `sellxpert` and `impl` (empty `DEFAULT_DOMAIN`) ask the user.
- **Theme**: `Brand.violet/blue/ink` and the dashboard blues (`Brand.royal*`, `Brand.navy*`) are derived from the env colours. Light colours were darkened so white text stays readable, so they can differ a little from RN.
- **Debug builds** get the `.debug` id suffix, so they install beside the signed RN / store app. Release keeps the plain id.
- **iOS flavours**: only `bhumesh` has one so far. It has its own scheme (`bhumesh.xcscheme`), `Debug/Release/Profile-bhumesh` build configs in `Runner.xcodeproj`, bundle id `com.sellxpert.bhumesh`, and its own icon set `AppIcon-bhumesh`. The app display name comes from the `APP_DISPLAY_NAME` build setting (`Info.plist` reads `$(APP_DISPLAY_NAME)`); existing iOS builds keep "Sellxpert Flutter". To add another iOS client, copy the `bhumesh` configs, scheme and icon set.
- **Bhumesh Realtors** (`bhumesh`): Android id `com.sellxpert.bhumesh`, app name "Bhumesh Realtors". Logo is `assets/flavors/bhumesh/logo.png` (wide) and `icon.png` (building mark); launcher icons generated from the same logo. `DEFAULT_DOMAIN` is empty in `env/bhumesh.json`, so login asks for the company URL until the real one is filled in. Colours (`#1F6FBF` blue, `#2F2F73` navy) are taken from the logo. Debug APK and release APK (debug-signed) and iOS simulator build all compile; not yet run on a device.
- **Bhumesh Play Store bundle**: `flutter build appbundle --release --flavor bhumesh --dart-define-from-file=env/bhumesh.json --build-number <n>` -> `build/app/outputs/bundle/bhumeshRelease/app-bhumesh-release.aab`. Signed with the upload key `android/app/bhumesh-upload.jks` (alias `bhumesh`), secrets in `android/key.properties` (both git-ignored, **back them up**). Signing is picked per flavor in `build.gradle.kts`; all other flavors still use the debug key. Raise `--build-number` for every Play upload.
- **Add a client**: add `env/<name>.json`, a `create("<name>")` block in `build.gradle.kts`, `android/app/src/<name>/res/` (icons + `values/strings.xml`), `assets/flavors/<name>/` and its entry in `pubspec.yaml`.
- Colours in `env` use `#RRGGBB`. Check `DEFAULT_DOMAIN`: RN env files have commented URLs, e.g. `soodone` uses `pratik.siplcloud.com`.

## 4. Known gaps / not verified

- Not built: Booking edit, visit selfie, Quotation, IVR, Report, Birthday, My Team Tree,
  Settings, Refer, Attendance PDF / team toggle, Admin Dashboard, Post.
- Role-wise permissions (Add / Edit / Delete visibility) are mostly left to the server.
- Field names come from the RN code; many responses were not checked against live data.
- Release APK uses the debug key: create a keystore before publishing to Play Store (RN's `.jks` files were not copied).
- Flavours: all 16 debug APKs build and show the right package and app name, but only `ssr` was run on an emulator. iOS flavour exists only for `bhumesh` (scheme + `Debug/Release/Profile-bhumesh` configs, bundle id `com.sellxpert.bhumesh`, `AppIcon-bhumesh`); other clients are Android-only. Debug builds are large, so run `flutter clean` between many builds.
- The Downline switch only affects the dashboard.

## 5. Run

`--flavor` is required. Pass the matching env file too:

```bash
cd sellxpert_flutter
flutter run --flavor ssr --dart-define-from-file=env/ssr.json                  # debug
flutter build apk --release --flavor ssr --dart-define-from-file=env/ssr.json  # build/app/outputs/flutter-apk/app-ssr-release.apk
```

iOS (only `bhumesh` is set up):

```bash
flutter run --flavor bhumesh --dart-define-from-file=env/bhumesh.json
flutter build ipa --flavor bhumesh --dart-define-from-file=env/bhumesh.json
```

Replace `ssr` with any flavour name above. VS Code launch configs for `sellxpert` and `ssr` are in `.vscode/launch.json`.

## 6. APK test round (2026-11-04)

Release APK (`sellxpert` flavour) tested on an Android emulator after login (`surya11.com`).
Screens opened: Home, Leads (list, detail, Create Lead), Visits, Follow-ups, Inventory, Projects,
Bookings (list, detail), Customers, Associates, My Team Tree, Attendance, Birthday, Posts, Quotation,
IVR, Expense. Nothing was added, edited or deleted.

**Fixed**

| Where | Issue | Fix |
|---|---|---|
| Booking detail | Final / Received / Due showed "-"; paging info and permission flags (Offset, PageSize, Add, Edit, Receipt*) listed as fields | `BookingRepository.detail` reads `Result.BookingDetail[0]` like RN |
| All tab screens | Yellow underline under the "v1.0.0 (1)" label | `TextDecoration.none` in `home_screen.dart` |
| Create Lead | Country code showed "+9" | `CodeField` padding / suffix constraints |
| Lead detail | Raw dates (`2026-11-04T00:00:00`) and raw ids (lead type, lead status, site leaded by) | `DetailFields` formats dates, hides numeric status / type / owner codes |
| Login | Error text stayed after typing; controllers not disposed | Error clears on input; controllers disposed |
| Birthday | Selected tab text was white on a light bar | `TabBar` label and indicator colours set |
| Quotation | Permission refusal was treated as an expired session and shown as "Could not load" | `ApiMessage`: refusal message is shown, no logout |
| Associates | Request sent numeric fields as strings and used offset + page size | Numbers sent as ints; `NextOffset = start + pageSize - 1` like RN |
| Lists | Generic "Could not load" hid the reason | Server message is shown; failures are written to the in-app log with response text and field types |

**Open**

- Associates (Active and Inactive) still fails. The server answers 400 with
  `Column 'associate_active' does not belong to table Table1.` for `api/Comman/GetAssociate`
  on `api-ios.surya11.com`. The request matches RN, so this looks like a backend bug.
- The test login has no Quotation "View Data" permission, so the Quotation list was not seen.
- Not checked: Quotation team view, Associates filters, add / edit / delete flows, and the
  Lead detail and Create Lead fixes on the latest APK (checked with `flutter analyze` only).
- Amounts are plain numbers (`20000000.0`), without ₹ or commas.
- The drawer's last item (Expense) sits close to the Logout line; scrolling was not checked.

In-app logs: long-press the version label (top left) to see recent API calls and errors.

## 7. Dark mode test (2026-11-04)

Settings → Appearance → Dark, on the emulator. Checked: Home, Leads (list, detail, Create Lead), Visits,
Follow-ups, Inventory, Projects, Bookings, Customers, Attendance, drawer, Settings.

**Fixed**

| Where | Issue | Fix |
|---|---|---|
| Live theme switch | Switching theme while the app was open left stale colours on tab pages (Home headings invisible, white Quick access card, invisible Follow-ups tabs) | `main.dart` marks every element dirty once after the theme flips |
| Leads list | Status chips with a near-black API colour vanished on the dark card | `lead_card.dart` falls back to an accent colour when the API colour is too dark in dark mode |
| Projects | Type pill (PLOT / APARTMENT) text was light on a white pill | Pill text uses `Brand.inkLight` |
| Lead detail | Date-time values (`2026-11-04T14:42:00`) shown raw | `DetailFields` formats them as `04 Nov 2026, 02:42 PM` |

**Second pass (full app)** - also checked: Visit detail, Inventory units grid, Associates, My Team Tree, Birthday, Posts,
Quotation, IVR, Expense, Report, Leads filter sheet, row menu, Source picker, Create Lead steps 1-3 (not saved),
Follow-up form and history, drawer (scrolls to Settings and Logout).

| Where | Issue | Fix |
|---|---|---|
| Inventory units | Status / Facing / Size chips were white with near-invisible text | Chips use the card colour and ink text |
| Visit detail | Raw ids and codes (Showphone, Site visited by, Updated by, Gender) | `DetailFields` hides numeric `_by`, `showphone` and `gender` codes |
| Detail screens | Long labels ("Customer father name") touched the value | Label column padded |

**Not fixed / not checked**

- My Team Tree is a server web page (`AssociatedForm/_TreeViewMobile`) with its own white card; it stays white in dark mode.
- The login screen is deliberately light in dark mode (white fields, dark ink text), so it stays readable. Its status bar icons are now forced dark; not seen on screen because that needs a logout.
- Add / edit flows were opened but nothing was saved, so success and error dialogs were not seen.

## 8. Booking fixes (2026-11-06)

Tested in the iOS simulator against `ca.sellxpert.in` (test account, test project "Testing YKR Commission").

| Where | Issue | Fix |
|---|---|---|
| Add Booking (`booking_form_screen.dart`) | Saved booking never appeared in the list or in approval; the server answered `200 "Request sent successfully"` but created nothing and only blocked the unit | Applicant `applicant_relation` was empty. RN starts it as `Self`. It now starts as `Self` and falls back to `Self` when cleared |
| Add Booking payload | Types differed from RN | Ids (`associated_id`, `unit_type`, `project_id`, `building_id`, `unit_id`, `bank_id`, `profession_id`) and amounts go out as numbers; `unit_size` as a number; empty `charge_amount` as `null` |
| Booking list (`modules_repository.dart`) | Without `Status` the server returns only approved bookings, so Pending and Rejected ones were missing | List now sends `Status: ["0"]` (all). The default view keeps only **Pending** and **Booked**; Rejected, Hold, Registry and Cancelled show only when a status chip is chosen |
| Booking filter (`list_filter.dart`) | No status filter | Status chips like RN: All (0), Hold (2), Booked (3), Registry (5), Cancelled (6), Pending (9999), Rejected (8888) |
| Booking card (`bookings_screen.dart`) | Different look from RN | RN layout: date, unit-type icon and booking id on the left; status chip, NAME, phone, project, unit, `Amount: received/final`, `Due Amount`, `By`, `Payment Plan` on the right. Non-approved cards are grey, tap shows "This booking is not approved". Pending cards show Approve / Reject buttons |
| Lead dropdown (visit form, `lead_form_screen.dart`) | Search did nothing: the server ignores `search` and returns every lead | Results are also filtered in the app |
| Associate photo (`widgets.dart`) | Server returns photo URLs on `ca.sellxpert.in` where the file is missing (404) | If the image fails, the same path is tried on the company's own API host |

**Verified:** save booking -> list shows it as Pending -> Approve -> list shows it as Booked (booking 361).
**Not verified:** Reject, Pending booking inside the default view on a second account, Android build.

**Side effects of testing:** test units Plot 20-28 of "Testing YKR Commission" and a few test bookings were created on the test account; free them from the web CRM if needed.

**How the cause was found:** the RN and Flutter save requests were printed in full and compared field by field; the only field that changed the result was the empty relation. If a booking is ever accepted but not created again, compare the applicant fields first.
