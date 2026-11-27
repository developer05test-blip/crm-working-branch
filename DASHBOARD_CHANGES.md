# Compact Dashboard – Changes

Compact dashboard ko web (`https://client.sellxperts.com/app/`) ke design ke hisaab se update kiya gaya.
Funnel (Lead-to-Visit Conversion) ka UI **unchanged** hai.

Files: `lib/features/dashboard/dashboard_screen.dart`, `compact_extras.dart`,
`dashboard_insights.dart`, `dashboard_repository.dart`, `lib/features/settings/settings_screen.dart`.

## 1. Compact dashboard UI

- **Collapsible cards** (`_MAccordion`): icon chip, title, optional bada count + caption, chevron.
  - Lead-to-Visit Conversion (funnel andar, unchanged)
  - CRM Projects (total projects count; andar Project Inventory)
  - Re-Inquiry, Assign Leads (neeche dekho)
  - Recent Activity (pehle se collapsible)
- **Featured Project card**: top-right par `Project | Posts` toggle. `Posts` -> `/posts`.
- **Hataya**: Quick Actions strip, "CRM Overview" card.
- **Section order** (web jaisa): Featured -> Today's Agenda -> Pending Tasks -> Fresh Leads -> Re-Inquiry -> Assign Leads -> Conversion -> Lead Source -> CRM Projects -> Recent Activity.
- **Header**: search box ki jagah search icon (bell ke paas). Downline switch sirf associates ko, alag choti row me.
- **Pending Tasks**: header me `View all ->` (Follow-ups ka Pending tab).

## 2. Today's Agenda / Pending Tasks – Follow-ups expand (`_MExpandTile`)

Follow-ups tile par tap karne se expand hota hai (web jaisa):

- `Lead | Visit` tabs, har tab me count badge.
- Status-wise list, 2 columns: rang ka dot, naam, count, progress bar.
- Status row par tap -> `/followups` list us status ke filter ke saath
  (`tab` = Today/Pending, `kind` = Lead/Visit, `status` = status id).
- Site Visits tile pehle ki tarah seedha list kholta hai (status-wise data API me nahi aata).
- Web me teesra `Revisit` tab hai; app API me sirf Lead/Visit statuses aate hain, isliye nahi banaya.

## 3. Calendar (top ka date pill)

- Naya filter bar: **All / Lead / Visit / Bookings**.
- Calendar ke dots aur din ki list filter ke hisaab se badalti hai.
- Bookings `booking_list_mobile` se aate hain (booking date par). Row tap -> booking detail.
- Day sheet ka title ab "Appointments".

## 4. Profile menu (avatar tap)

- **Dashboard Style** row (Classic / Compact / Focus screen kholti hai).
- **Theme** toggle: Light / Dark.
- Settings screen se Appearance section aur Dashboard style tile hata diye gaye.

## 5. Re-Inquiry aur Assign Leads cards

UI ready hai. Backend endpoints abhi nahi hain, isliye cards me numbers ki jagah `–` dikhta hai
(nakli data nahi). API aate hi numbers apne aap bhar jaate hain.

App code: `DashboardRepository.reInquirySummary()` / `assignLeadSummary()`,
providers `reInquiryProvider` / `assignSummaryProvider`.

### Backend API spec

Dono `GET`, auth/response format existing `GetLeadToVisitFunnel` jaisa (`Status`, `Message`, `Result`).
Optional query: `teamwise=1` (Downline ON hone par; apna + team ka data). Counts integers.

Periods: **Today** = aaj, **ThisWeek** = last 7 days (aaj mila ke), **ThisMonth** = month ki 1 tareekh se aaj tak.

**1. Re-Inquiry** – `GET api/presale/LeadReport/GetReInquirySummary?teamwise=1`

```json
{
  "Status": true,
  "Message": "Success",
  "Result": { "Today": 3, "ThisWeek": 5, "ThisMonth": 6 }
}
```

**2. Assign Leads** – `GET api/presale/LeadReport/GetAssignLeadSummary?teamwise=1`

`SelfAssigned` = user ne khud assign ki, `AssignedByOthers` = doosron ne user ko assign ki, `TotalAssigned` = dono ka total.

```json
{
  "Status": true,
  "Message": "Success",
  "Result": {
    "Today":     { "SelfAssigned": 0, "AssignedByOthers": 0,  "TotalAssigned": 0 },
    "ThisWeek":  { "SelfAssigned": 2, "AssignedByOthers": 5,  "TotalAssigned": 7 },
    "ThisMonth": { "SelfAssigned": 4, "AssignedByOthers": 11, "TotalAssigned": 15 }
  }
}
```

Error par `{ "Status": false, "Message": "..." }` bhejna; app card ko `–` par rakhta hai.

## 6. Lead-to-Visit Conversion card

- Period tabs (Today / This Week / This Month) badalne par card band ho jata tha aur graph gayab ho jata tha.
  Wajah: naya funnel data load hote waqt card ka widget badal jata tha (state reset).
  Fix: loading state bhi `_MAccordion` me hai, isliye card khula rehta hai (andar period tabs + spinner).
- Agar server funnel API fail ho aur lead data bhi na mile, card chhupta nahi; andar tabs aur **"No data"** dikhta hai.

## 7. Lead Source Analysis – donut chart

Horizontal bars ki jagah web jaisa donut chart (`_SourceCard`, `_DonutPainter`):

- Left: donut, beech me total leads (count animate hota hai).
- Right: legend – rang ka dot, source ka naam, count, percent.
- Top 5 sources alag, baaki "Other" me; Other 0 ho to halka dikhta hai.
- Rang: `#142B5A #1C3FD0 #315CFD #5C86FF #8FB0FF #C3D5FF` (web jaise).
- Period tabs same; tab badalne par chart dobara animate hota hai. Data na ho to "No leads from any source".
- Web ka `Custom` date-range tab app me abhi nahi hai.

## 8. Bug fix – Notifications screen

`notifications_screen.dart`: tap / pull-to-refresh par `setState() callback argument returned a Future`
exception aata tha (`setState(() => _future = ...)` arrow Future return karta hai).
Ab naya Future pehle banta hai, phir `setState` block me sirf value set hoti hai; refresh me `await` bhi hai.

## 9. Run

`--flavor` aur env file zaroori hain:

```bash
flutter run -d <device-id> --flavor sellxpert --dart-define-from-file=env/sellxpert.json
```
