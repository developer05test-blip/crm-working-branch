# Call Management Analytics API

The Flutter screen `lib/features/calls/call_analytics_screen.dart` calls this endpoint.
If it is missing or fails, the app falls back to computing the figures from
`api/IVRCalling/GetIVRCalling/{userId}`, so the screen works either way.

## Request

`POST {base_url}api/CallAnalytics/GetCallAnalytics/{userId}`

Headers: same as every other endpoint (`Authorization: Bearer …`, `User-Token`, `Company-Id`).

Body (JSON):

| Field         | Type   | Notes                                                        |
|---------------|--------|--------------------------------------------------------------|
| `FromDate`    | string | `yyyy-MM-dd`, inclusive                                      |
| `ToDate`      | string | `yyyy-MM-dd`, inclusive                                      |
| `AssociateId` | int    | `0` = all associates (within the user's downline)            |
| `Status`      | string | `All`, `Connected` or `NotConnected`                         |

```json
{ "FromDate": "2026-11-14", "ToDate": "2026-11-14", "AssociateId": 0, "Status": "All" }
```

## Response

A call is **connected** when `Duration > 0` and status is not `missed`.
All durations are in **seconds**. `DayOfWeek`: 1 = Monday … 7 = Sunday. `Hour`: 0–23.

```json
{
  "RespCode": "1",
  "RespMsg": "Success",
  "Result": {
    "Summary": {
      "TotalCalls": 23,
      "UniqueAssociates": 1,
      "ConnectedCalls": 19,
      "ConnectedPercent": 82.6,
      "NotConnectedCalls": 4,
      "NotConnectedPercent": 17.4,
      "TotalTalkSeconds": 2760,
      "AvgTalkSeconds": 146
    },
    "BestTimeToCall": { "Label": "12 PM - 2 PM", "ConnectionRate": 100 },
    "BestDayToCall": { "Day": "Saturday", "CallsPicked": 19 },
    "DelayCallAverage": { "AvgDelaySeconds": null, "TotalDialCalls": 0 },
    "PeakLabel": "3 PM - 5 PM",
    "PeakHours": [
      { "Hour": 10, "TotalCalls": 1, "ConnectedCalls": 1 },
      { "Hour": 13, "TotalCalls": 4, "ConnectedCalls": 4 },
      { "Hour": 15, "TotalCalls": 4, "ConnectedCalls": 3 },
      { "Hour": 16, "TotalCalls": 11, "ConnectedCalls": 9 },
      { "Hour": 17, "TotalCalls": 1, "ConnectedCalls": 1 }
    ],
    "CallsByDay": [
      { "DayOfWeek": 6, "Day": "Sat", "Connected": 19, "NotConnected": 4 }
    ],
    "CallsBySource": [
      { "Source": "Not a lead / Unknown", "TotalCalls": 18, "ConnectedCalls": 16 },
      { "Source": "Digital Marketing", "TotalCalls": 3, "ConnectedCalls": 2 },
      { "Source": "Reafrence", "TotalCalls": 1, "ConnectedCalls": 0 },
      { "Source": "WEBSITE", "TotalCalls": 1, "ConnectedCalls": 1 }
    ],
    "CallsByAssociate": [
      {
        "AssociateId": 101,
        "AssociateName": "prashant gupta",
        "Role": "Business Associate",
        "TotalCalls": 23,
        "ConnectedCalls": 19,
        "NotConnectedCalls": 4,
        "ConnectionRate": 82.6,
        "AvgTalkSeconds": 146
      }
    ],
    "Associates": [ { "Id": 101, "Name": "prashant gupta" } ]
  }
}
```

Notes for the backend:
- `BestTimeToCall` = the 2-hour window with the highest connection rate (ties: more calls).
- `BestDayToCall` = the weekday with the most connected calls.
- `PeakLabel` = the 2-hour window with the most calls. Only hours with calls need be returned.
- `DelayCallAverage.AvgDelaySeconds` = average delay before a missed/new-lead call was dialled back; `null` when not tracked.
- `CallsBySource.Source` is the lead source of the number dialled; empty = not a lead.
- `Associates` fills the Associate dropdown (it should list everyone the user may filter by, not only people with calls in range).
