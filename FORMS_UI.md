# Forms UI Redesign

Flutter app ke forms ko creative aur consistent banane ke liye kiye gaye changes.

## Shared widgets — `lib/ui/form_kit.dart`

| Widget | Kaam |
|---|---|
| `FormSection` | Titled white card jisme related fields group hote hain (gradient icon chip + title + subtitle). `accent` color change kar sakte hain. |
| `FormHero` | Form ke top par gradient banner (icon, title, subtitle). |
| `FormStepper` | Numbered circles + progress line; complete steps par tick. `titles`, `current`, `onTap`. |
| `GradientButton` | Full-width gradient CTA, `busy` par loading spinner. |
| `FormActionBar` | Sticky bottom bar: optional Back button + gradient primary button. |
| `fieldDecoration(label, icon:, required:)` | Prefix icon ke saath standard `InputDecoration`. |

## Theme — `lib/ui/theme.dart`

`inputDecorationTheme` update: halka fill (`#F7FAFD`), soft border, focus par brand-blue 1.8px border, error border red, floating label brand blue, prefix icon focus par blue.

## Dropdown picker — `lib/features/associates/choice_picker.dart`

- `ChoiceField` me optional `icon` param.
- Bottom sheet: drag handle, "Select <label>" title, chuna hua option tick + highlight, server-side search (`onSearch`).

## Screens (forms)

| Screen | Changes |
|---|---|
| Lead / Site Visit | 3-step `FormStepper`; sections; icons; bottom `FormActionBar`. IVR se aane par phone prefill (bina `fromLead` ke). |
| Customer | `FormHero` + sections; `GradientButton`. |
| Expense | Sections Expense / Bill details. |
| Follow-up | Icons + `GradientButton`. |
| Associate | `FormStepper` + `GradientButton`. |
| Booking | `FormStepper` + `FormActionBar`. |

## List cards

- **Lead / Visit card** (`leads/lead_card.dart`): status ke rang ki left bar + halka header tint, chhota status pill, Project / Assign to / Source icon-rows, sirf Call button + `⋯` menu.
- **Follow-up card** (`followup/followup_card.dart`): compact, 4 lines (naam+status, phone•project, Next|Last|Reg, #id•By•age), right me History/Add/Call.

## RN se ported modules (naye)

| Module | Files | RN source | API |
|---|---|---|---|
| **Quotation** list | `quotation/quotation_screen.dart`, `quotation_repository.dart` | `crm/src/Screens/Quotation/Quotation.tsx` | `api/QuotationMobile/GetAll` (My/Team toggle, search, 10/page), `Delete?id=` |
| **Quotation** form | `quotation/quotation_form_screen.dart` | `QuotationForm.js` | `api/v1/getDDllistForIOSQuotationId` (associate / customer / charges / valid-for), `api/v1/getDDllistForIOS` (project type, projects), `api/v1/inventory` (unit detail), `api/QuotationMobile/Save`, `GetById?id=` (edit). Print = `PDF_URL` external open. |
| **IVR** | `ivr/ivr_screen.dart` | `IVRScreen/IVRScreen.tsx` | `api/IVRCalling/GetIVRCalling/{userId}` — call list, Call, Add new Lead (phone prefill), Add follow-up (Lead_Id ho to), Play recording (external). |
| **Guest login** | `auth/auth_repository.dart` (`guestLogin`), `auth/guest_home_screen.dart`, Login screen "Guest Login" button | `Login/LoginContainer.js` | `api/associate/guest/GetCredential` → `api/associate/guest/login`. Session `isGuest=true`, kabhi persist nahi hota. Guest ko sirf Projects + Inventory dikhta hai, Booking button hidden. |
| **My Team Tree** | `team/team_tree_screen.dart` (pehle se) | `MyTeamTree/MyTeamTree.js` | WebView `…/AssociatedForm/_TreeViewMobile?id=` — RN jaisa hi. |

Drawer me Quotation aur IVR ab `/coming-soon` nahi, apni screens kholte hain (`app_router.dart`).

### Abhi baaki / known gaps

- **My Documents** (Settings) aur **Create Booking** (lead/visit/inventory se) abhi "coming soon" hain.
- IVR: follow-up add karne ke baad `UpdateIVRCalling` (call ko follow-up se link karna) abhi nahi hai.
- Quotation: form me naya customer add karne ka button customer form kholta hai; wapas aane par list refresh hoti hai, naya customer auto-select nahi hota.
- Quotation: Total RN jaisa hi = unit amount + charges − discount (charges hidden hon tab bhi jodte hain).

## Verify

```bash
flutter analyze lib   # No issues found
flutter run -d <simulator-id>
```

## Bug-fix round (review of the old RN UI)

| # | Issue | Fix |
|---|---|---|
| 1 | Blank login showed a server validation error | Client check for Company URL / email / password before any request (`login_screen.dart`) |
| 3 | Add button covered Follow-up / History on cards | Add button hides while scrolling down, list has 88px bottom space (`lead_module_screen.dart`, `paged_list.dart`) |
| 5, 9 | Customer details / edit empty | Customer APIs use `customer_master_id` (not `uid`); edit prefill reads RN keys (`customer_name`, `customer_phone`, `customer_email_id`, `customer_Aadhar`, ...) |
| 7 | Associate photo missing | `InitialAvatar(imageUrl:)` shows `associate_profile_pic` / `profile_pic_url`, initial as fallback |
| 8 | Bank details looked mandatory | Section marked optional; `bank_id` `0` no longer counts as a chosen bank (only a chosen bank needs account / IFSC / address, as RN) |
| 10 | Customer -> Add Lead | Row menu: Add new Lead (`AddLead` permission), Edit / Delete follow the list's permission flags, phone masked unless `uid == 1`, as RN |
| 11, 12 | Mobile / Aadhar / PAN / email validation | `core/validators.dart`: 10-digit Indian mobile (6-9), 5-15 digits for other codes, 12-digit Aadhar, `ABCDE1234F` PAN, email; used in Lead, Visit and Customer forms |
| 13 | Site visit save "Network Error" | Error now shows the server message or status and is written to the app log (`/app-logs`) |
| 14, 15 | Booking approval | Pending bookings show Approve / Reject (`aprroval_add` permission) with the RN approval sheet (`api/v1/getBooking_Approval_Detail`, `api/Booking/Decision`); Add Booking follows `booking_add` |
| 16 | Downline toggle | Associates get a Downline switch by the title of Lead, Visit and Follow-up lists: ON sends `Self=1` (whole downline), OFF `Self=0` (own data), the list reloads and the server decides the data. Hidden for the admin (id 1), as RN (`ui/downline_toggle.dart`) |
| 17 | Back exited the app | Back returns to the Home tab first; on Home it asks before exiting |
| 18 | Expense print server error | PDF is downloaded like RN's `PDFView` and opened via the share sheet (`core/pdf_opener.dart`), also used for Quotation print |
| 6 | Upcoming EMI / EMI Due missing | `charges_flag` is now read from the login response like RN (profile API as fallback) |
| 19 | Post | New feed: posts, images, like / unlike, likes list, comments (`features/post`), opened from the dashboard header and the drawer |
| - | Create Booking from lead / visit / inventory | Opens the booking form instead of "coming soon" (customer / unit are not prefilled yet) |

### Needs a decision

- **Notification "Could not load" (item 2) and Team Tree loader:** both hosts are plain `http`. Android already has a domain exception; iOS needs an `NSAppTransportSecurity` entry in `ios/Runner/Info.plist`.
- **"Hot Visist" (item 4):** the text comes from the server's inquiry status master, not the app.

## Theme, dashboards, login and splash (latest round)

| Area | What changed | Where |
|---|---|---|
| Theme | Settings > Appearance: System / Light / Dark, saved on the device. Colours follow the theme through `Brand.ink / card / surface / fill / line` (login and splash stay light) | `core/app_settings.dart`, `ui/theme.dart`, `main.dart` |
| Dashboard style | Settings > Dashboard style: Classic, Compact or Focus, with a preview of each; saved on the device | `features/settings/dashboard_style_screen.dart`, `dashboard_screen.dart` |
| Compact dashboard | Redesigned from the HTML mock-up: light header (brand, sync time, bell, avatar, greeting, date pill, search, Downline), Featured Project carousel, quick-action strip, Today's Agenda, Pending Tasks, Fresh Leads, Conversion, Lead Source, Recent Activity, CRM Overview, Project Inventory | `dashboard_screen.dart`, `compact_extras.dart` |
| Appointments calendar | Date pill opens a month calendar; dates with follow-ups show a dot; tapping a date opens that day's follow-up list (name, phone, Lead or Visit tag, project, time, status; row opens the detail) | `compact_extras.dart` |
| Graphs | Fresh Leads (daily bars, Today / Week / Month), Lead-to-Visit Conversion ring, Lead Source bars, collapsible Recent Activity. Today / This Week / This Month switch is shared by Conversion and Source | `compact_extras.dart`, `dashboard_insights.dart` |
| Focus dashboard | Donut of open tasks, today banner, "Jump to" pills, pending-by-status bars | `dashboard_screen.dart` |
| Project list | Shorter photo cards: type pill, name and address over the photo, Booked / Available / Site visit boxes and a "% sold" bar | `projects/projects_screen.dart` |
| Follow-up card | Avatar, status, colour-coded next follow-up (overdue red, today amber, later blue), history and "+ Follow-up" pills | `followup/followup_card.dart` |
| Login | Figma layout: logo header, Welcome, hero with chips, Login / Guest Login toggle, Company URL. Entrance animation in stages | `auth/login_screen.dart` |
| Hero and splash | Animated city skyline (rising towers, twinkling windows); splash adds ripples behind the logo, a tagline and bouncing dots. Drop a photo at `assets/images/login_hero.jpg` to replace the skyline | `ui/skyline.dart`, `auth/splash_screen.dart` |
| iOS | `NSAppTransportSecurity`: http allowed for `finalnotification.siplcloud.com` and for WebView content (Team Tree) | `ios/Runner/Info.plist` |
| App logs | The Clear option is removed from the logs screen and from the version dialog (Copy and Share remain) | `common/app_logs_screen.dart` |

### Notes on the compact dashboard data

- The graphs and the calendar are built from the latest 200 rows of the lead, visit and follow-up lists, so very old dates can be missing on busy accounts.
- "Converted to visit" means a lead of the period that has a site-visit record; the visit list has no separate "completed" flag.
- Not built from the mock-up: inline Lead / Visit / Revisit tabs under the agenda tiles, the full-screen Site Visits page, and the Project | Posts switch on the featured card.


## Searchable dropdowns (latest round)

Every dropdown in the add forms now opens the searchable bottom sheet from `choice_picker.dart`. No plain `DropdownButtonFormField` is left in the app.

| Area | What changed | Where |
|---|---|---|
| Shared helpers | `showChoiceSheet` (single select), `showMultiChoiceSheet` (multi select with checkboxes and a "Done (n)" button) and `CodeField` (country code selector) | `associates/choice_picker.dart` |
| Lead / site visit form | Projects picker is now a searchable multi-select (was a plain checkbox list) | `leads/lead_form_screen.dart` |
| Customer form | Profession uses the searchable `ChoiceField` | `customers/customer_form_screen.dart` |
| Follow-up add | Inquiry status uses `ChoiceField` | `followup/add_followup_screen.dart` |
| Booking payment sheet | Payment mode, Payment type and Received type use `ChoiceField` | `bookings/booking_detail_screen.dart` |
| Phone fields | Country code (+91 etc.) opens the search sheet in the customer, lead and associate forms | `customer_form_screen.dart`, `lead_form_screen.dart`, `associate_form_screen.dart` |

Already searchable before this round: booking, quotation, associate, expense and attendance forms.

Checked with `flutter analyze` (no errors or warnings). The app was built and launched on the iPhone 17 Pro simulator, but the new pickers were not tapped through end to end.
