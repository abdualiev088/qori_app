# Design decisions

## Sign-in screen: email first (2026-11-19)

Picked from a prototype with three directions.

- **Chosen: email first.** One email field, then the server says whether the email has an account. A known email gets a password step ("Welcome back"). A new one gets name + password ("Nice to meet you"). Apple and Google sit below an "or" divider. Hifdth turns blue on the second step, as when it speaks elsewhere.
- **Opens from** the profile button on Home. The app stays usable without an account.
- **Backend:** `lib/data/auth_api.dart` calls the Django API (`Backend Qori app`, contract in its `docs/api.md`). The server checks the password rules too, and its errors show next to their field. Closing the Apple or Google sheet does nothing. Widget tests use `test/fake_auth_api.dart`.
- **Sync (2026-11-19):** on first launch the app gets a guest account, so progress syncs before sign-up. `lib/data/progress_sync.dart` queues each save while offline, and merges the device's progress into the account on every sign-in.
- **Kept from the mockups:** the glass back button, Hifdth above the title, a black Apple button, a white Google button, the green primary button, and the Terms footer.
- **Fixed over the mockups:**
  - Real Apple and Google logos, and an icon in each field.
  - 16 px input text.
  - Next/Go keyboard actions and iOS autofill hints.
  - Errors show only after the first submit, next to their field, and clear while typing.
  - A loading spinner, and no double submit.
  - Live password rules ("8+ characters", "A number").
- **Rejected:**
  - *Classic* (the mockup layout with Sign in / Create account tabs). It asks for the most at once (tabs plus three methods), and people often pick the wrong tab.
  - *Social first* (Apple and Google up front, email folded away). It costs email users an extra tap and still needed a "New to Qori? Create account" switch.

## Player tab: surah list by juz, with a mini-player (2026-11-20)

Picked from a prototype with three directions (`player-list-proto/DECISION.md`).

- **Chosen: Juz.** The Player tab opens on "Surahs" by Alijon Qori: one section per juz ("Juz 18 الجزء ١٨" and its range), each a white card of surah rows. A surah that spans juz appears in each, and rows that don't start at ayah 1 read "Continues · ayahs 142–252" and open the player there.
- **Search and juz row:** one sticky block with the search field and juz buttons 1–30. The current juz is filled dark green, fully memorized ones get the mint wash and ring. Search is forgiving about names ("yaseen", "kahf") and covers numbers, meanings ("cave") and Arabic without diacritics; results are one flat list, and Enter opens the first.
- **Rows** show the star filled by the memorized share (from the real `LearnedStore`), a check when memorized, and a "30/52" bar on whole rows in progress.
- **Player for any surah:** the screen slides in (native iOS push, 360 ms in, 260 ms back; none under Reduce Motion) with a glass back button. The ayah list runs to the bottom edge and the panel floats over it. Position and selection are saved per surah.
- **Text and audio** come from a `SurahSource` (`lib/data/surah_source.dart`). All 114 surahs' text is bundled (quran-uthmani and Sahih International, from api.alquran.cloud, `assets/quran/quran.json`). Only Al-Qalam has audio (Alijon Qori, bundled); other surahs say "Audio … is coming soon" and their play controls are off.
- **Mini-player** above the nav on the list while a surah is active: the surah, "Ayah 30 of 52 · repeat 2 of 3", play/pause and ×, with a thin progress line. It enters in 220 ms (a 10 px rise), leaves in 150 ms, and hides while the player is open. Leaving the player keeps the audio going. Opening a surah only shows its text (nothing selected, no panel) until an ayah is tapped; that makes it the active surah and stops the old one.
- **Rejected:**
  - *Index* (one flat list with All / Learning / Not started / Memorized filters). Quickest when you know the surah, but it ignores the Mushaf structure that hifz students plan around.
  - *Resume* (a "Continue" card plus sections grouped by progress). Its resume job is now done by the mini-player, and grouping by status hides where a surah sits in the Mushaf.

## Recitation audio: downloaded per ayah, kept on the device (2026-11-20)

- **The server hands out URLs, not audio.** Each surah's list (since 2026-11-26 a file in the bucket, see below) gives each ayah's file with its URL, size, sha256 and length. In production the files sit in object storage (S3 or Cloudflare R2) behind a CDN. Django never streams audio, so many listeners cost CDN bandwidth, not server time.
- **Files never change at a URL.** Their names include their checksum, so phones and the CDN can cache them forever. A corrected recording gets a new name.
- **Downloaded on first play, kept forever.** `lib/data/audio_cache.dart` stores files by checksum in the app's support folder, which iOS doesn't clear, and verifies each download before keeping it. A downloaded ayah plays offline.
- **Neighbours are fetched while an ayah plays.** The ayah before and after start downloading as soon as playback starts, so next and previous begin at once. The cache doesn't fetch further ahead, to avoid spending data on ayahs that may never play.
- **One Basmala for every surah.** The reciter's Basmala is Al-Fatihah's ayah 1, listed as ayah 0 for surahs 2–114 (not 9). Because files are stored by checksum, it's downloaded once.
- **Al-Qalam stays bundled.** `RemoteSurahSource` plays bundled audio where it exists and downloads the rest. Which surahs have audio comes from the bucket's `manifests/recitations.json`, saved so it's known offline.
- **Rejected:**
  - *Bundling all audio.* Al-Qalam alone is 18 MB.
  - *Streaming each ayah from Django.* Every play would hit the server, and nothing would work offline.
  - *Downloading a whole surah up front.* That wastes data for someone who listens to one ayah, and Al-Baqarah has 286.

## Audio lists live next to the audio, not on the API (2026-11-26)

- **Chosen:** the R2 bucket holds the files and their lists. `manifests/recitations.json` says which surahs each reciter has; `manifests/<reciter>/NNN.json` lists a surah's ayahs with URL, size, sha256 and length (the shape the API would have returned). `tools/recitations/publish.py` builds and uploads both. The app reads them straight from the bucket (`defaultAudioUrl()`, `--dart-define=QORI_AUDIO_URL`).
- **Why:** audio no longer waits for the backend, and the API server spends nothing on listeners. The lists hold no user data, and the files are public anyway. Only the upload key can change them, and it lives in `tools/recitations/.r2.env`, not in the app or git.
- **Caching:** audio files never change at a URL (cached for a year); the lists keep their names, so they're cached for 5 minutes. A fixed recording reaches phones on their next launch.
- **Until release** the bucket is reached at its rate-limited r2.dev address; before release it moves to our own domain behind the Cloudflare CDN. Then only `defaultAudioUrl()` and the lists' `--base` change; the files stay.
- **Rejected:** *importing the lists into the Django database.* It adds a server hop and a dependency on the backend for content that is the same for everyone.

## First release without placeholders (2026-11-23)

- **Chosen:** ship TestFlight and Google Play internal testing with only what works: sign-in, Quran progress with sync, the Player. The bottom nav has two tabs, Home and Player. Home shows the greeting, Hifdth's card and Quran progress.
- **Removed until the schedule exists:** today's sessions, the daily goal and the streak (they showed made-up times and a permanent 0), and the empty My Method and Settings tabs. Hifdth stays happy because nothing can put the user behind yet.
- **Android id** is `com.abdualiev088.qori`, the same as the iOS bundle id; Google Play never allows changing it after the first upload. The app is called "Qori" on both home screens.
- **Rejected:** keeping the cards with a "coming soon" label. Testers would judge the app by numbers that never move.

## Memorization plan: one method, 33 repetitions (2026-11-24)

From the My Method prototype (`~/method-proto`, `FLUTTER_PROMPT_33.md`), cut down to a single method. This brings back the My Method tab and Home's plan, goal and streak that the first-release cut (above) removed while they were placeholders; Settings stays out.

- **One method, no picker.** My Method explains "33 repetitions" in full on the first visit. After that it opens straight on Set your plan, with "How it works" folded at the top. Editing the plan doesn't fold it or restart its diagram.
- **The pace is in mushaf lines, not ayahs**, because ayah lengths vary from a few words to a page. Each ayah's length is estimated from its letter count, in the 15-line Madani mushaf. Lessons always end on a whole ayah and keep short surahs whole.
- **Tasks on Home replace the placeholder sessions.**
  - A study day has a Morning recitation (33× the last three lessons) and an Evening new lesson.
  - Ticking a task fills the Daily goal and the Streak, and finishing the day says well done.
  - Hifdth worries when a task's time passes without a tick.
- **On the device only, for now.** The plan isn't tied to an account, so it works signed out. Syncing it is planned.
- **Rejected:**
  - *A list of methods* (the prototype's eight). The spec asks for one, and a single method keeps the setup short.
  - *Ayahs a day.* An ayah count means very different amounts in Al-Baqarah and Juz ʿAmma.

## 2026-11-25 · My Method form: grouped and quieter

- **Chosen:** settings grouped into white cards (range as two stops on a line, pace, rest day as a sliding segmented control), one-line copy, At a glance cut to three facts, a summary card whose day count rolls on change. The save button is grey while there is nothing new to save.
- **Rejected:** keeping the paragraph of instructions and the six At a glance tiles (too much to read before acting); dimming the button to 60% when disabled (a pale green still looks tappable).

## 2026-11-25 · Settings tab and three languages

- **Chosen:** Flutter gen-l10n (`lib/l10n/*.arb`, `flutter_localizations` + `intl`), four locales: en, ru, uz (Latin), uz-Cyrl. Uzbek Cyrillic is transliterated from the Latin file with a short list of fixed exceptions (months, weekday abbreviations, "email"). Dates and plurals are formatted from the ARB files, not from `intl` date symbols, so Uzbek Cyrillic gets real month names. English stays the default instead of following the phone.
- **Rejected:** a hand-rolled string map (no plurals, Material's own texts stay English); following the system language now (the user asked for English by default).
- **Settings contents:** Language, Playback (repeat, then next ayah), About. Account stays behind Home's profile button.

## 2026-11-25 · The name stays Qori

- **Tried and reverted:** renaming the app to "Hifz" everywhere, bundle id included (`com.abdualiev088.hifz`). It needed a new signing profile and new sign-in setup, so the app is back to **Qori** with `com.abdualiev088.qori`. The rename is in the history (e08788a) if it is wanted again.

## 2026-11-26 · A day calendar on Home

- **Chosen:** the second reference: a "‹ Today ›" pill over a strip of seven white day cells with state badges, above Hifdth's card. Picking a day switches the card to that day (read-only); the pill opens a month grid in a bottom sheet. The Streak card became a ring with the longest streak, since the strip already shows the week.
- **Rejected:** arrows that only browse weeks (the card would never show another day); expanding the month in place (pushes the whole page down); a dark widget style (first reference) that doesn't match Home.
- **Then:** the greeting and date line went; the pill moved into the floating glass top bar, and today's cell became solid green with the date number, so today is found first.

## 2026-11-26 · Skipped evenings move the lesson

- **Chosen:** the schedule follows the ticks. A lesson only counts as learned when its evening is ticked; otherwise it moves to the next study day and the plan grows by one day. Each learned lesson is recited on the three study mornings after its evening, so a skipped evening just adds nothing to those mornings.
- **Rejected:** "the last three learned lessons" every morning (a skip would stretch one lesson's recitations over more days); keeping the fixed calendar (the app would ask to recite lessons that were never learned).

## 2026-11-26 · Account moves into Settings

- **Chosen:** the account row (name, email, or "Sign in") heads Settings; Home's profile button is gone, leaving the top bar to the day pill and the offline cloud. Language rows show only each language's own name, with the script in brackets for Uzbek.
- **Rejected:** keeping the profile button as a second way in (two entry points, and it crowded the top bar next to the day pill).

## 2026-11-27 · Signing settings in an xcconfig, with a local override

- **Chosen:** the team and bundle id live in `ios/Flutter/Signing.xcconfig` (team `MKY9D343NM`, `com.abdualiev088.qori`), not in the Xcode project. A git-ignored `ios/Flutter/Signing.local.xcconfig` overrides them on one Mac, so a developer without access to the paid team runs on their own iPhone with a free Personal Team and `com.abdualiev088.qori.dev` (a separate app next to the TestFlight copy). Codemagic has no local file, so it signs with the shared team.
- **Entitlements too (2026-12-07):** `CODE_SIGN_ENTITLEMENTS` (Sign in with Apple) moved into the same file, because a free Personal Team can't sign that capability; the local file clears it, so Apple sign-in doesn't work in such a build, while Google and email still do.
- **Why:** the bundle id belongs to the paid team, and an individual account can't add other developers for signing.
- **Rejected:** keeping a different team as an uncommitted edit in project.pbxproj (easy to commit by mistake, conflicts on every pull).

## 2026-11-27 · One press animation and one loader for every button

- **Chosen:** a shared `PressScale` (`lib/widgets/press_scale.dart`) on every tappable thing. Buttons shrink to 0.96 while pressed (the big auth buttons 0.97; large areas such as the mini player and the sign-in art 0.98; nav tabs 0.92) over 150 ms ease-out, and spring back the same way. A quick tap still shows the press for 100 ms, which is why the sign-in buttons used to look dead. List rows (Settings, account, surah list, ayahs, today's tasks) tint edge to edge while only their content presses in to 0.98, so a row never pulls away from its card. Material buttons get it through `PressScale.passive`. Nothing moves with Reduce Motion.
- **Loader:** iOS-style rotating lines (`LineSpinner`, Flutter's `CupertinoActivityIndicator`, no new package). Every button that waits on the server shows it in front of its label, in place of its icon: Continue, Sign in, Create account, Apple, Google, "Forgot password?", Save name, Log out, and the reset-password and delete rows. Only the button that was tapped spins, the label stays, taps are ignored meanwhile, and the colors don't change. The player's loading view uses the same spinner.
- **Left as they are:** the plan's −/+ stepper keeps its instant tint with no motion, because it's tapped many times in a row.
- **Rejected:** Material ripple everywhere (it doesn't fit the glass look); a spinner replacing the whole label (the button stops saying what it's doing); a progress line along the edge; presses below 0.95 except the small nav icons (they look exaggerated).

## 2026-12-07 · App icon from the HIFZ logo

- **Chosen:** the icon is `assets/brand/hifz-logo.svg` (Hifdth with an open "HIFZ" book on emerald), rendered square and full-bleed, with no alpha, at 1024 px, then scaled to every iOS AppIcon and Android mipmap size. The SVG's own rounded-corner clip is dropped, because iOS rounds icons itself and App Store Connect rejects transparency. To regenerate, render the SVG without its `clip-path`, flatten it, and resize it (macOS `qlmanage` + `sips`; no package added).
- **Not done yet:** an Android adaptive icon (separate foreground and background layers), and iOS dark/tinted variants.

## 2026-12-07 · Splash with a blink, and three onboarding pages for new installs

- **Splash, chosen:** the native launch screen is just the app background (#F4F7FB, no image), and Flutter draws the logo over the app for about 1.1 s: scale 0.94 → 1 with a strong ease-out while fading in (350 ms), Hifdth's eyes close to a sliver and open once (120 ms), then the layer fades out ease-in (250 ms, quicker than the entrance). The eyes are drawn live over `assets/brand/splash_mark.png` (the logo without its eyes) so they can blink. The app builds underneath the whole time, so the splash adds no wait. Reduce Motion: no movement, 0.5 s hold.
- **Aurora (2026-12-09):** behind the logo, soft radial glows in the brand colors (mint, emerald, teal, a pale gold glint, and a mint halo behind the logo) bloom up from the bottom while fading in, then drift a few pixels until the splash leaves; after a pastel-aurora reference, recolored to the app's greens. Painted as radial gradients, not blurred shapes, so it costs almost nothing. Still with Reduce Motion.
- **Splash, rejected:** a static native splash image (no blink); a longer sequence with the book opening or letters drawing in (pretty once, slow every launch); a bounce on the logo.
- **Onboarding, chosen:** three swipeable pages (meet Hifdth, the 33-repetitions method, listen and repeat) with live illustrations made from app widgets, then "Set up my plan" straight into My Method, plus a quiet "Sign in" link for returning users. Only on a new install (no flag, no plan, no progress), so updating users skip it. Page illustrations drift and fade with the swipe; dots stretch into a pill for the current page.
- **Onboarding, rejected:** asking for the plan inside onboarding (duplicates My Method's form); showing it to everyone after this update; a sign-in wall before the app.

## Only iPhone, no iPad (2026-12-17)

- **Chosen: iPhone only** (`TARGETED_DEVICE_FAMILY = 1`). App Store does not require iPad support. iPads can still install Qori and run it as an iPhone app in compatibility mode.
- **Why:** an iPad version needs its own layout, its own review on iPad and 13" screenshots, and the screens are drawn for a phone.
- **Rejected: iPhone and iPad** (`"1,2"`). Once a version ships with iPad support, Apple does not let later versions drop it, so starting with iPhone only keeps the choice open.
