# Lead / Visit list UI – Changes

Reference: `leads (30).html` (SellXpert – Lead Management). Leads aur Visits dono list screens ab usi design me hain.

Files: `lib/features/leads/lead_card.dart`, `lib/features/leads/lead_module_screen.dart`,
`lib/features/leads/lead_api.dart`, `lib/features/home_screen.dart`, `lib/ui/paged_list.dart`,
`lib/features/common/list_filter.dart`, `lib/ui/source_logo.dart` (new).

## 1. Lead card (`lead_card.dart`)

- Safed card, rounded corners, patli border + halka shadow, left side par 3px status-color strip.
- Header: 40px avatar, naam (navy, 3 lines tak), neeche phone + date (calendar icon ke saath).
- Call button (38px rounded square, light blue) aur 3-dot menu right side par.
- Status pill (uppercase, dot ke saath) header ke neeche.
- Divider ke baad rows: Project, Assign to + Source (right side), Visited by, Lead age.
- Follow-up chip: `Overdue` (red) / `Due today` (amber) / `Follow-up` (blue) + date, ya "No follow-up scheduled".
  Date `next_followup_date`, `followup_date` ya `next_followup` key se aati hai (API me sahi key confirm karni baaki hai).
- Assigned lead par top-right corner me "Assigned" tag; call / menu buttons uske neeche 16px gap ke saath.
- **Call button** ab card ke **neeche right corner** me (36x36); header me sirf 3-dot menu.
- Pehle ka logic same hai: `restricted` rows (All visit) par contact / call / menu nahi, popup menu items unchanged.

## 2. Source logo (`lib/ui/source_logo.dart`)

- Source naam ke aage gola brand logo (`SourceLogo`): Facebook, Instagram, Google, WhatsApp, YouTube, LinkedIn,
  X, 99acres, MagicBricks, Housing, NoBroker, Website, Walk-in, Referral, Call, SMS, Mail, Automation, Newspaper / hoarding.
- Koi image asset ya package nahi; brand colour + icon / letter se draw hota hai. Match source naam ke andar ke shabd se
  hota hai. Unknown source par grey gola + pehla akshar.

## 3. Screen layout (`lead_module_screen.dart`, `paged_list.dart`, `list_filter.dart`)

- Tabs: chhoti scrollable pills (white + border, active = solid primary) aur har tab par **count badge**.
- Search box aur Filter button ek hi row me (`PagedList.searchTrailing`); filter button light-blue rounded square,
  active filters ka red badge pehle jaisa.
- Status chips: chhoti pills, selected = navy.
- **Add button** ab header me sirf **+ icon** (`AddHeaderButton`, 36x36). Floating "Add lead / Add visit" button hata diya.
  Save ke baad list `leadReloadProvider` se reload hoti hai.
- Header title "Site Visits" ki jagah **"Visits"** (jagah kam thi, title kat raha tha).

## 4. Tab counts (`lead_api.dart` → `count()`)

- Har tab ke liye ek request (max 500 rows) aur `rows.length` badge me dikhta hai; 500+ par "500+".
- Downline toggle aur list reload ke saath counts dobara aate hain.
- Server se real total mile to `count()` me wahi use karna better hoga (abhi response me total key confirm nahi hui).

## 5. Multi-select + bulk Assign (`lead_card.dart`, `lead_module_screen.dart`)

- Card par **long-press** se selection shuru hota hai; phir tap se aur cards select / unselect hote hain.
  Selected card par blue border + avatar ki jagah tick; selection ke dauran call button chhup jata hai.
- Top par "N selected" bar (`lib/features/leads/lead_selection_bar.dart`, `LeadSelectionBar`): **X** (selection clear) aur **Assign (N)** button.
  Bar alag file me hai aur `lead_module_screen.dart` me sirf `LeadSelectionBar(visit:, onAssigned:)` jodta hai. Assign existing `AssignSheet` kholta hai
  (ids comma-separated: `api/lead_assign` / `api/visit_assign`), save ke baad selection clear + list reload.
- **All / None**: pehli selection ke baad bar me "All" button aata hai, jo open tab ki sab loaded rows select karta hai
  (scroll se aur rows load hone par dobara All dabana padega); sab selected hone par "None" se hata sakte hain.
  Rows `PagedList.onRowsChanged` se aati hain, har tab apni selectable ids module ko deta hai.
- Sirf wahi rows select hoti hain jo assign ho sakti hain: closed / restricted (All visit) / visited rows aur
  `allowAssign == false` (status filter All) par selection nahi.
- State: `leadSelectionProvider(visit)` (lead aur visit ki alag selection).
- Assign button plain InkWell hai (app theme ka FilledButton full-width hai, Row me layout crash karta tha).

## 6. 3-dot menu navigation (`lead_card.dart`)

- **Add followup** -> `openAddFollowup` (Add New Followup screen, lead / visit dono ke liye).
- **Add Selfie** (sirf visit rows) -> camera / gallery chooser -> `addVisitSelfie`, upload ke baad list reload.
  (Visit detail screen wala same flow; simulator me is account par apni visit nahi thi, isliye selfie flow test nahi hua.)

## Check kiya (iOS simulator)

- Call button bottom-right, long-press select, "2 selected" bar, Assign sheet khula (save nahi kiya),
  X se selection clear, 3-dot -> Add followup screen khula.
- Assign save, Selfie upload aur visit rows par menu check nahi hue.

## 7. Image crop (selfie, associate photo, associate document)

- Naya helper `lib/core/crop_image.dart` -> `cropPickedImage(path, square:, title:)` (package `image_cropper`).
  Cancel par `null` (image drop, upload nahi hota); native cropper start na ho to original path wapas.
- **Square (1:1) crop**: visit selfie (lead card menu, visit detail, lead / visit form) aur associate profile photo.
- **Free crop**: associate document upload.
- Android: `UCropActivity` manifest me joda. iOS: `NSCameraUsageDescription` / `NSPhotoLibraryUsageDescription` Info.plist me joda
  (pehle nahi the; camera se selfie par iOS crash kar sakta tha).
- Check: iOS simulator me card menu -> Add Selfie -> gallery -> "Crop selfie" screen khula, Cancel se upload nahi hua.
  Associate photo / document, lead-form selfie aur Android check nahi hue.

## 8. Compact search field (sab lists)

- `lib/ui/search_field.dart` -> `compactSearchDecoration(hint)` + `compactSearchTextStyle` (~36px high, 13.5px text, 19px icon).
- Use: `PagedList` (Leads, Visits, Customers, Quotation, Bookings, Projects, Inventory, Associates, Expense...),
  `record_list.dart`, `open_projects_screen.dart`. Filter button bhi 40 -> 36px.
- Bottom-sheet pickers (`choice_picker`, filter sheet, inventory units sheet) ka search field pehle jaisa.

## 9. Compact header (sab screens)

- `AppBarTheme.toolbarHeight` 56 -> **46** (`lib/ui/theme.dart`), isse har screen ka heading bar chhota hua.
- Search field ke upar 8px (section 8) aur Leads / Visits me tab pills ke upar 6px gap (`lead_module_screen.dart`),
  taaki heading ke neeche thodi jagah rahe.

## 10. Filter button search ke sath + search spacing

- Jin lists me filter pehle se tha, uska button ab search field ke bagal me hai (`PagedList.searchTrailing`):
  Leads, Visits, Follow-ups, Customers, Bookings, Associates. Neeche ki header row (status chips / segment) ab sirf chips / segment rakhti hai.
- Quotation, Projects, Expense, Attendance, Inventory me filter feature hai hi nahi, isliye wahan koi naya filter nahi joda.
- Spacing: `PagedList` me search ke upar 8px (pehle) aur neeche 8px (pehle 2px). Isse search ke neeche wali field
  (chips, segmented button, summary card) search se chipakti nahi. Leads / Visits chips ka extra top margin hataya.

## 11. Source ke saath count (`lead_card.dart` -> `leadSourceCount`)

- Source naam ke baad `(N)` dikhta hai (blue), jab row me source-count field ho. Field ka exact naam abhi confirm nahi hua:
  helper aise key dhundta hai jisme `source` ke saath `count` / `cnt` / `times` / `total` / `repeat` ho
  (jaise `source_count`, `lead_source_count`, `SourceCnt`); `source_history` list ho to uski length.
  Count na mile ya 0 ho to kuch nahi dikhta (pehle jaisa).
- Confirm karne ke liye `LeadApi.list` pehli row ke source / count / history jaise fields `AppLog` me likhta hai
  (`ROW source fields: {...}`), app ke logs screen me dekh sakte hain. Sahi key alag ho to `leadSourceCount` me badal dena.
- Check: field-matching ka unit test chala (source_count, lead_source_count, SourceCnt, source_history, lead_count ignore).
  App me nahi dekha (simulator device ab nahi hai).

## 12. Associate / Customer list card: plain white

- Dono list cards (`associates_screen.dart`, `customers_screen.dart`) par jo halka blue gradient tint tha hata diya;
  ab card poora white (border ke saath) hai. Drop shadow in cards par pehle se nahi thi.
- Check: `flutter analyze` + iOS simulator build compile hua. Screen par nahi dekha (simulator device ab nahi hai).
