# MandiMitra — Build Plan (module by module)

> A selling assistant for farmers: **where to sell, when to sell, and how much actually reaches your pocket.**
> Built as a Flutter Android app, with free services only. Each module is built, tested, and signed off before the next one starts.

---

## 1. Final feature list (merged)

| # | Feature | Source | Decision | Notes |
|---|---|---|---|---|
| F1 | Net-profit mandi comparison | Both | ✅ Core | Rank mandis by **net amount in hand**, not by price |
| F2 | Sell-now-or-wait forecast | Both | ✅ Keep | Show a **price range + confidence**, never a promise. Include holding cost (storage, spoilage, urgent cash need) |
| F3 | Truck pooling | Both | ✅ Keep (farmer-to-farmer) | Listing truck owners comes later (v2). Cost is split by quantity |
| F4 | Live mandi status (crowd reports) | Both | ✅ Keep | Reports carry a timestamp, **fade after a few hours**, and pass reputation + duplicate checks |
| F5 | Fair-price check on trader offers | GPT | ✅ Keep | Cheap to build because it reuses F1 data. Strong demo moment |
| F5b | Sales ledger (offers, sales, payment status) | GPT | ✅ Keep | Simple personal record |
| F5c | Trader ratings | GPT | ⚠️ Later, limited | Only from logged sales, shown as aggregates, no free-text accusations (legal/abuse risk) |
| F6 | Farmer community | GPT | ⚠️ Cut down | No chat rooms in v1 (they need moderation). Instead: short "mandi experience" posts on each mandi page |
| F7 | Telugu voice assistant | GPT | ✅ Keep (late module) | Free on-device speech-to-text + TTS, with Gemini free tier for understanding |
| F8 | Price alerts | Mine | ✅ Keep | "Chilli up ₹400 at Guntur today" |
| F9 | Offline mode + low-end phone UX | Mine | ✅ Keep | Last prices cached; big buttons; Telugu first |

**v1 scope (to keep it finishable):** Andhra Pradesh + Telangana mandis only; 6 crops: red chilli, cotton, paddy, groundnut, tomato, onion.

---

## 2. Tech stack (all ₹0)

| Part | Choice | Why |
|---|---|---|
| Mobile app | **Flutter** (Dart), Riverpod for state, go_router | One codebase, good for beginners, Claude Code writes it well |
| Backend / database | **Supabase** free tier (Postgres + Auth + Realtime + Storage) | No server to write or host; realtime needed for F4 and F3 |
| Login | **Google sign-in** (via Supabase) | Phone-OTP login needs paid SMS. Every Android phone already has a Google account |
| Mandi price data | **data.gov.in** Agmarknet daily-price API (free key) + Agmarknet historical downloads | Real, official data |
| Daily data job + ML | **Python** scripts; daily fetch via Windows Task Scheduler on a PC in India (data.gov.in blocks foreign IPs; moves to Supabase in Module 11); GitHub Actions runs tests | Fetches prices daily, runs forecasts, writes to Supabase |
| ML | pandas, scikit-learn, LightGBM/XGBoost | Forecast + baseline comparison |
| Maps / distance | **OpenStreetMap** (flutter_map) + **OpenRouteService** free key (road distance) + Nominatim (one-time geocoding of mandis) | No Google Maps billing |
| Push notifications | **Firebase Cloud Messaging** (free) | Alerts, pool requests |
| Voice | speech_to_text (Android's recogniser, Telugu `te-IN`), flutter_tts, **Gemini API free tier** | Free |
| Distribution | APK on **GitHub Releases** | Play Store ($25) is optional, later |

---

## 3. Prerequisites (do these before Module 1)

### 3.1 Install
1. **Flutter SDK** (stable) — follow flutter.dev "Get started → Android".
2. **Android Studio** — for the Android SDK, platform tools and (optional) emulator.
3. **VS Code** with the Flutter + Dart extensions (optional, for reading code).
4. **Git** + a **GitHub** account.
5. **Python 3.11+**.
6. **Claude Code**.
7. Run `flutter doctor` until everything for Android shows ✅.

### 3.2 A real Android phone
- Turn on **Developer options → USB debugging**. Testing on a real phone is faster than the emulator and needed anyway for GPS, mic and notifications.
- If your laptop has 8 GB RAM or less, skip the emulator completely.

### 3.3 Free accounts / keys (save them in a password manager, never commit them to GitHub)
| Account | What you get |
|---|---|
| data.gov.in | API key for mandi prices |
| supabase.com | Project URL + anon key |
| openrouteservice.org | API key (road distances) |
| Google AI Studio | Gemini API key (voice assistant, Module 10) |
| Firebase console | Project for push notifications (Module 9) |

### 3.4 Learn just enough (2–3 days)
- Dart basics: variables, classes, `async/await`, lists/maps.
- Flutter basics: widgets, `StatelessWidget` vs `StatefulWidget`, layouts (Column/Row/ListView), navigation.
- How to read a Flutter error and how to run `flutter run` on your phone.
- (You already know APIs/databases from web work — that transfers directly.)

### 3.5 Field facts to collect (very important for real numbers)
Talk to 2–3 farmers or a commission agent and note down, for your area:
- Commission agent %, market fee %, hamali (loading/unloading) per bag/quintal.
- Typical truck / tractor hire rate (per km or per trip) and capacity.
- Which mandis they actually go to, and why.
These become the **default values** in F1 (users can always edit them).

---

## 4. Modules

Each module has: **Goal → Build → Done when (tests)**. Do not start the next module until every "Done when" item passes.

### Module 0 — Hello app (setup check)
- **Build:** `flutter create mandimitra`; run on your phone; push repo to GitHub; add `PLAN.md` (this file) and `CLAUDE.md`.
- **Done when:**
  - [ ] Default counter app runs on your real phone.
  - [ ] Repo on GitHub; `.gitignore` excludes `.env` / keys.

### Module 1 — Data foundation (no app UI yet)
- **Goal:** Real mandi prices flowing into our own database every day.
- **Build:**
  - Python script: fetch today's prices from data.gov.in for AP + TS and the 6 crops → upsert into Supabase `prices` table.
  - `mandis` table: name, district, state, lat/lng (geocode once with Nominatim, then **manually check** the AP/TS ones).
  - Historical backfill: download 2–3 years of Agmarknet data for the 6 crops (for ML in Module 6).
  - GitHub Actions workflow: run the fetch script daily at ~18:00 IST.
- **Done when:**
  - [ ] API data is confirmed **fresh** (today's or yesterday's date). If not, switch source before continuing.
  - [ ] 3 random prices in our DB match the Agmarknet website exactly.
  - [ ] Running the script twice creates no duplicate rows.
  - [ ] GitHub Action ran successfully on its own for 2 days.
  - [ ] ≥ 90% of AP/TS mandis have correct coordinates.

### Module 2 — App skeleton, login, profile, language
- **Build:** Supabase connection; Google sign-in; profile setup (name, village via GPS or picker, crops grown, language); bottom navigation (Home, Compare, Mandis, Pooling, My Sales); Telugu + English text files (i18n).
- **Done when:**
  - [ ] Sign in → close app → reopen → still signed in.
  - [ ] Profile saved in Supabase and shown correctly.
  - [ ] Switching language changes every visible label.
  - [ ] Row Level Security on: a user can read/write only their own profile.

### Module 3 — Price explorer
- **Build:** Pick crop → list of nearby mandis with today's modal/min/max price and distance; mandi detail page with a 30-day price chart; cache last results for offline use.
- **Done when:**
  - [x] Prices shown match the DB for a chosen crop + mandi.
  - [x] Chart shows correct 30-day history.
  - [x] Airplane mode → last prices still visible with "last updated" time.

### Module 4 — Net-profit comparator ⭐ core
- **Build:**
  - Inputs: crop, variety, quantity (quintals), grade, start location.
  - For each candidate mandi: road distance (OpenRouteService, cached), transport cost, loading/hamali, commission + market fee (defaults from 3.5, all editable).
  - Pure Dart function `calculateNetReturn()` with unit tests.
  - Results screen: ranked mandis, net amount, "₹X more than nearest mandi", cost breakdown, open route on map.
- **Done when:**
  - [x] Unit test with the reference example passes exactly:

    | | Nellore | Guntur | Vijayawada |
    |---|---|---|---|
    | 50 q × price | 4,50,000 | 5,00,000 | 4,85,000 |
    | − transport | 3,000 | 9,000 | 6,000 |
    | − loading/other | 2,000 | 3,000 | 2,500 |
    | − commission (1%) | 4,500 | 5,000 | 4,850 |
    | **= net** | **4,40,500** | **4,83,000** | **4,71,650** |

    → best = Guntur, +₹42,500 vs Nellore.
  - [x] Edge cases: zero quantity, mandi with no price today (shows "no recent price", not ₹0), very far mandi.
  - [x] Distances within ~10% of Google Maps for 3 test routes.
    - 2026-12-06: Narasannapet −6% ✅, Kothavalasa +10%, Pendurthi +16% ❌. Cause: profile start point is 6.5 km east of Jonnavalasa village (pin and ORS route OK). Re-check after the profile location is corrected.
    - 2026-12-06: origin mismatch explained; route and pins verified (profile location now Vizianagaram).
  - [x] Every result screen shows the "estimate only" note.

### Module 5 — Fair-price check + sales ledger
- **Build:** "Check an offer": enter trader's offer → compare with recent reference modal price for that crop/variety/mandi → show difference and a checklist (grade, moisture, weighing, deductions, payment terms). "My Sales": record offers and final sales (qty, price, deductions, paid / pending).
- **Done when:**
  - [x] Offer ₹9,300 vs reference ₹10,000 shows "₹700 lower per quintal".
  - [x] Sales saved, edited, and listed per user only.
  - [x] Payment status filter (pending/paid) works.
    - 2026-12-06: unit/widget/SQL tests pass (RLS: other user sees 0 rows); on phone: four verdicts, prefill, deductions/net, part→paid, overdue, season summary, filters verified.

### Module 6 — Sell-now-or-wait forecast (ML)
- **Build (Python):**
  - Features: past prices (lags, rolling means), arrivals, day-of-week, month/season, festival flags.
  - Models: **naive baseline** (tomorrow = today) and **seasonal baseline** vs **LightGBM/XGBoost**.
  - Backtest on the last 6 months; output 1/3/5-day forecasts with a **range** (quantile models or residual intervals).
  - Daily GitHub Action writes forecasts to a `forecasts` table.
- **Build (app):** "Sell now or wait?" card: forecast range + confidence, minus holding cost (storage/day, spoilage risk by crop, user's urgency) → simple verdict: *Sell now* / *Waiting may help* / *Uncertain*.
- **Done when:**
  - [x] Model beats the naive baseline on held-out data (report MAPE for each crop). If it doesn't for a crop, the app shows "no reliable forecast" for that crop — that's an honest, acceptable result.
  - [x] Predicted ranges contain the actual price ~80% of the time in backtest.
  - [x] Card never shows a single number without its range.

### Module 7 — Live mandi status (crowd reports) + mandi posts
- **Build:** Report form (vehicles waiting, unload wait, crowd level, buyers active, market open?) — only allowed when the user's GPS is near that mandi. Live status on mandi page via Supabase Realtime. Reports fade (weight drops) over ~4 hours. Short "experience" posts per mandi.
- **Done when:**
  - [ ] Report from phone A appears on phone B within ~5 seconds.
  - [ ] Report attempt from far away is refused.
  - [ ] Status older than 4 h shows "no recent reports".
  - [ ] Same user can't spam (rate limit, e.g. 1 report / 20 min / mandi).

### Module 8 — Truck pooling
- **Build:** Post a trip (crop, quantity, destination mandi, date/time window, pickup village). Matching: same mandi, overlapping time window, pickup within X km, combined quantity ≤ vehicle capacity. Send/accept/reject requests; cost split proportional to quantity; shared trip card with pickup points.
- **Done when:**
  - [ ] Unit test: ₹9,000 truck, 50 q + 30 q → ₹5,625 + ₹3,375.
  - [ ] Two test accounts can find each other, request, accept; both see the confirmed trip.
  - [ ] Over-capacity matches are not suggested.
  - [ ] Phone numbers shared only **after** both accept.

### Module 9 — Alerts & notifications
- **Build:** FCM setup; price alerts (crop + mandi + threshold); pool request alerts; daily evening summary (optional). Alerts evaluated in the daily Python job.
- **Done when:**
  - [ ] Setting a threshold just below today's price triggers a notification after the job runs.
  - [ ] Pool request notification arrives on the other phone.
  - [ ] User can turn each alert type off.

### Module 10 — Telugu voice assistant
- **Build:** Mic button → Telugu speech-to-text → Gemini (free tier) extracts intent + slots (crop, quantity, question type) as JSON → app calls **our own** F1/F2/F5 logic (the AI never invents prices) → answer built from real results → Telugu text-to-speech.
- **Done when:**
  - [ ] "Naa daggara 50 quintals mirchi undi. Ekkada ammithe ekkuva labham vastundi?" → opens comparison for 50 q chilli and speaks the top result.
  - [ ] 10 test phrases (written in a test file) give the right intent ≥ 8/10.
  - [ ] Unclear speech → asks again instead of guessing.
  - [ ] Every spoken number comes from app data, never from the model.

### Module 11 — Polish, field test, release
- **Build:** Onboarding screens, empty states, error messages, app icon, splash; test with 3–5 real farmers; fix top issues; build release APK; README with screenshots; 2-minute demo video.
- **Build:** Move daily fetch to Supabase scheduled function (pg_cron / Edge Function, Mumbai region) — replaces the Windows Task Scheduler job (data.gov.in blocks non-Indian IPs, so GitHub Actions can't fetch).
- **Done when:**
  - [ ] A farmer can complete "compare mandis" without help.
  - [ ] No crash in a 30-minute session on a low-end phone.
  - [ ] Release APK on GitHub Releases; README + demo video done.

---

## 5. How to work each module with Claude Code

1. Keep this file as `PLAN.md` in the repo root.
2. Prompt Claude Code like:
   > "Read PLAN.md. Implement **Module N** only. Write the unit tests listed under 'Done when'. Don't touch other modules. When finished, tell me how to run and test it."
3. Run the app and tests yourself on your phone.
4. Bring the results (test output, screenshots, any errors) back to this chat → we check every "Done when" box together → only then move to Module N+1.

---

## 6. Database tables (first draft)

| Table | Key columns |
|---|---|
| `profiles` | id, name, village, lat, lng, language, crops[] |
| `mandis` | id, name, district, state, lat, lng |
| `prices` | mandi_id, crop, variety, grade, date, min, max, modal, arrivals — unique(mandi, crop, variety, date) |
| `forecasts` | mandi_id, crop, date_made, horizon_days, low, mid, high, model |
| `cost_defaults` | state, crop, commission_pct, market_fee_pct, hamali_per_q, transport_per_km |
| `mandi_reports` | mandi_id, user_id, created_at, vehicles_waiting, wait_minutes, crowd_level, buyers, is_open |
| `mandi_posts` | mandi_id, user_id, created_at, text |
| `sales` | user_id, crop, mandi_id, qty, offer_price, final_price, deductions, payment_status |
| `trips` | user_id, crop, qty, mandi_id, window_start, window_end, pickup_lat, pickup_lng, capacity |
| `trip_requests` | trip_id, requester_id, status |
| `alerts` | user_id, crop, mandi_id, threshold, direction |

---

## 7. Resume line (when done)

*Built MandiMitra, a Flutter + Supabase app that ranks agricultural markets by estimated net farmer return using live government mandi data, with LightGBM price-range forecasts (backtested against naive baselines), real-time crowdsourced market status, farmer truck-pooling, and a Telugu voice assistant.*
