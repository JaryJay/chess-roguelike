class_name Achievement

## Also the achievement's ID in App Store Connect
var id: String
var display_name: String
var description: String
## Such as "pieces/rook" or "relics/crozier"
var icon: String
## How many times to do it
var goal: int
## Made up by the Play Console. Not reported to Google Play while this is empty.
var google_id: String
