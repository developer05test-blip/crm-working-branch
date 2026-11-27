# Detail screens, Inventory filter aur Assign – Changes

Files: `lib/ui/paged_list.dart`, `lib/features/leads/lead_detail_screen.dart`,
`lib/features/leads/lead_card.dart`, `lib/features/leads/lead_module_screen.dart`,
`lib/features/bookings/booking_detail_screen.dart`, `lib/features/customers/customers_screen.dart`,
`lib/features/inventory/inventory_units_view.dart`.

## 1. Lead / Visit / Booking / Customer detail

- **Hataye gaye fields** (in 4 screens se poori tarah): Color code, Text color, Flat type name, Booking add,
  Interested in, Country code, Associate no, Filters, LeadsVisit.
  - `DetailFields` me naya `collapsible` flag; hidden keys `_isHiddenKey` se filter hote hain.
  - `booking_address` jaisi keys safe hain (flat type name / booking add exact match hote hain).
- **Details section collapsed**: baaki saara data "Details" tile (ExpansionTile) ke andar hai, expand karne par hi dikhta hai.
- **Duplicates hataye**: header / summary card me jo keys pehle se dikh rahi hain (`skipKeys`, `_summaryKeys`)
  wo Details me dobara nahi aati. Same value wali entries bhi hat jaati hain.
- **Shared by** aur **Lead time**: upar ke summary card me **Source** ke niche dikhte hain (Details me nahi).
- Associates, Profile, Reports ka purana "More details" behaviour unchanged.

## 2. Inventory > Project > Inventory list > Filter

- **Search button hataya**.
- **Auto apply**: Status / Facing / Size (aur Building / Floor) me option chunte hi filter lagta hai aur list refresh hoti hai.
- **Dropdown me search box** (`_PickSheet`) – Status, Facing, Size sab me.
- **"All" ek hi baar**: API ka "All" entry filter karke sirf ek "All" (sabse upar) dikhta hai.

## 3. Lead list > Filter > Status "All" par Assign

- Status filter "All" (lead: `999`, visit: `all`) lagne par three dots menu me **Assign nahi dikhta**
  (`LeadCard.allowAssign`), kyunki "All" me closed / booked rows bhi aate hain.
- Baaki status filters (Pending, Visited, Assigned lead...) me Assign pehle jaisa.

## Check

`flutter analyze` – koi error / warning nahi (sirf purani `curly_braces` info). App chala kar screens nahi dekhi gayi.
