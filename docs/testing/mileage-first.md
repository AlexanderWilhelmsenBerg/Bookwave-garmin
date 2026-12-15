# Mileage First development test

## Install and compare the layout

1. Pick the `BookWave-watchface-<target>.prg` for your model. Use `fenix843mm` for the fēnix 8
   43 mm AMOLED or `fenix847mm` for 47/51 mm AMOLED. Solar and Pro have different targets.
2. Connect the watch by USB. Copy the PRG to **Internal Storage → GARMIN → APPS**, safely
   disconnect and select **BookWave Mileage First** in the watch-face picker.
3. Use the watch-face picker’s **Customize** menu to enable **Preview sample readings**. Check
   the red 82% battery ring, lavender 64% book ring, and turquoise 28% chapter ring from the edge
   inward. The large time and two mileage totals should be easy to read without clipping.
4. Turn preview off to check the real clock and ISO week, steps, battery and heart rate. Compare the
   two mileage totals to Garmin Connect. They are based on local recorded running activity.
   A ≥ prefix means the watch history does not establish coverage through the period boundary,
   and a dash means there is no usable total. Skin Δ is reserved for a supported overnight reading.
5. Enable Garmin’s always-on mode and let the face sleep. Verify the dim center time and that
   waking the watch restores the full face.

## Protected playback

1. On the matching Android build, connect the watch through Garmin Connect. Select **Mileage First**
   and turn off preview. Leave the Garmin BookWave Companion closed.
2. Start a book with known chapter markers in Android BookWave. Check **Phone**, both progress
   rings, and changes through 30 seconds of playback, a chapter transition, a seek and pause.
3. Repeat after a phone reconnect and after restarting the watch. Lock or switch the active
   BookWave profile. Check that readings clear and a delayed old update cannot bring them back.
   When disconnected, last readings can be cached before the 30-minute expiry.
4. Repeat with a locally playing BookWave Audio book. The **Watch** source uses a protected
   complication, so it needs a face and a provider signed by the same Garmin developer key.
   Use a matching-signer set on a spare/empty watch or rebuild with the installed publisher’s key.
   Keep installed publisher data intact. The provider currently supplies book progress. Native
   audio chunks have no guaranteed mapping to an Audiobookshelf chapter.

The direct phone inbox works independently of the Companion and its signing identity. Older
Android builds can still use the matching-key Companion complication until the face receives
direct phone data. CI signs each target with a temporary key.

## Optional Yr weather

The face displays current Garmin weather when a recent reading is available. Any location name is
the locality supplied for Garmin's most recent weather fix. A fresh Yr reading takes precedence.

The optional Node weather proxy in `tools/weather` needs a configured HTTPS endpoint on a trusted
host. Review the [MET Norway terms](https://api.met.no/doc/TermsOfService) before using the service.
Set `BOOKWAVE_MET_USER_AGENT` to the application name and operator contact, run
`node tools/weather/server.mjs`, then expose only `GET /weather` through the host's HTTPS gateway
to the loopback listener (default port 8781). Use a private or rate-limited gateway for testing.
Configure the full HTTPS URL ending in `/weather` in **BookWave Companion** app settings.

After Garmin weather has synced, select **Refresh Yr weather** in Companion. This sends the recent
weather-fix coordinates rounded to two decimal places to the configured proxy. The proxy caches the
MET Norway Locationforecast response and honors upstream expiry and backoff. Only the rounded
temperature, retrieval time and the watch's existing weather locality are published to the face.
The face has no network access. If Yr is stale or unavailable, the face shows fresh Garmin weather
with its own label or a dash.

## Acceptance

Record watch model, firmware, PRG digest and signing fingerprint. Check foreground rendering and
sleep/wake on each supported size, private source discovery, closed/disconnected publisher,
local run-history completeness and Yr fallback after expiry. Device acceptance remains open.
