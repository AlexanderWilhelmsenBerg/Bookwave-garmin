# BookWave Complications feed

Both apps publish protected complication **id0** with ComplicationPublisher permission. A future
consumer needs the same developer signing key as the publishers.
CI generates temporary per-job keys, so use the retained local key for cross-app testing and upgrades.
The Mileage First development watch face consumes this feed. The Running Data Field remains deferred.

The value is one atomic string, with unit UNIT_INVALID, constant shortLabel BookWave and **no numeric
ranges**. Numeric ranges compile but Garmin rejects them at runtime for this string-valued resource.

`1|source|observedAtMs|eventAtMs|state|positionMs|durationMs|privacy|title|chapter`

When a phone snapshot includes a valid integer pair `chapterPositionMs` and `chapterDurationMs`,
Companion uses version 2 and appends `|chapterPositionMs|chapterDurationMs` to the same fields.
The wire snapshot schema keeps its existing major version and both fields are optional. Omitted,
malformed or out-of-range chapter data still yields a valid whole-book v1 update. Current Android
builds send the chapter title only. Provider-local chunks do not define canonical chapter boundaries.

Source is PHONE or GARMIN. Event time -1 means unknown; duration0 means unknown. State is playing,
paused or unknown; privacy authorized or redacted. Title/chapter are bounded to80 characters before
escaping `%`, `|`, newline and carriage return as `%25`, `%7C`, `%0A`, `%0D`. Other Unicode is retained.
No book/profile/server/credential identifiers are published. Unknown version/invalid field values must
render unavailable. Split before decoding escapes; absence/uninstalled publishers also render unavailable.

Companion publishes validated persisted PHONE snapshots; their updatedAt is observation time, not an
original listening event. Restored/closed playing snapshots become unknown. Provider publishes actual
GARMIN progress/events; native chunk transitions are not known ABS chapter titles. Closing publishes
unknown state and preserves the actual event time. Neither projection writes server playback progress.
A later consumer must label cached/stale state using observation age; stored playing never proves
continued playback or current connection. Source ambiguity never resolves by max(position).

Normal updates persist before publishing. Privacy clears overwrite all title/chapter/progress/event/state
values, trying runtime clearing even when storage fails. A disconnected watch cannot receive a phone
clear until reconnect. Protected access and cross-app delivery/battery behavior still need GF01–07
physical acceptance; simulator publish/clear success does not prove subscriber behavior on hardware.

Companion can also publish a separate protected complication at id 1 with
`YR1|receivedEpochSeconds|temperatureC|placeName`. It carries no coordinates or account data.
The renderer expires readings after two hours. Setup and fallback behavior are documented in
[Mileage First testing](testing/mileage-first.md).

## Background phone progress

The Mileage First face is also a send-only Android Mobile SDK target, using its manifest ID
`e472ee8260be4891a7fcdb644a9220bf`. Activate the face once to register Garmin’s
`registerForPhoneAppMessageEvent()`. The callback accepts a v1 dictionary with `at` in epoch
milliseconds and Boolean `clear`. Updates add Boolean `playing` and one or both integer display
percentages `book` and `chapter` (0 through 100). A clear has no playback values.

Android sends from the existing live playback projection and profile/privacy gate. There are
no titles, account, profile, book IDs or credentials on this lane. The face retains the latest
projection in its own storage, rejects earlier readings after a clear, and expires display
values after 30 minutes. Once the direct lane has received data, a stale Companion observation
cannot replace it. The watch's Audio Provider still publishes through its protected complication,
so local playback continues to use the existing source selection and signing boundary.
