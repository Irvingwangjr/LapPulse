# New iOS App — 5-Minute Human-Only Checklist

> Everything else (SwiftUI/StoreKit 2 code, 5-language transcreation, Bundle ID registration, Xcode 27 Cloud Signing CI, TestFlight upload, 174-territory pricing, subscriptions, screenshots, Review Notes, API submission, and 24×7 `indie-gcp` monitoring) is automated.

## The ONLY 3 Steps Apple Requires a Human to Click (~5 mins total)

### Step 1 — Create the App Shell in App Store Connect (30 seconds)
Apple's App Store Connect REST API does **not** expose `POST /v1/apps`.
1. First let the agent run `scripts/asc_factory.py register-bundle --config app.yaml`.
2. Open **App Store Connect → Apps → `+` → New App**:
   - Platform: **iOS**
   - Name: *(from `app.yaml`)*
   - Primary Language: **English (U.S.)**
   - Bundle ID: *(pick the one registered in step 1)*
   - SKU: *(from `app.yaml`)*
3. Copy the new numeric **App ID** into `app.yaml` → hand back to the agent!

### Step 2 — Click "App Privacy" Nutrition Label (30 seconds)
Apple's REST API does not support creating/publishing App Privacy disclosures.
1. Open **App Store Connect → Your App → App Privacy → Get Started**.
2. For local-first privacy apps: select **"No, we do not collect data from this app"** → **Save** → **Publish**.
3. *(Export Compliance is already automated via `ITSAppUsesNonExemptEncryption = NO` in `Info.plist` — no click needed!)*

### Step 3 — Physical iPhone TestFlight Check + 15-Second Demo Video + First-Time IAP Link (3–4 minutes)
1. Install Build #1 via **TestFlight** on a real iPhone.
2. Tap through Onboarding → Core Flow → **Open Paywall** (verify localized trial & lifetime prices render cleanly with zero crash!).
3. Record a clean **15–25 second screen recording** showing core features + Paywall (no Control Center pull-down at the end, or let `scripts/preflight_audit.py --trim-video` auto-trim the last 2 seconds!).
4. Hand the `.mp4` to the agent → agent attaches Build + video + Review Notes + creates all IAPs/Subscriptions (`READY_TO_SUBMIT`) via API.
5. **One-time First-IAP Click (20 seconds — Apple REST API limitation)**: On the `v1.0` page in App Store Connect, scroll to **In-App Purchases and Subscriptions → `+`** → check your Monthly / Yearly / Lifetime items → **Save** → **Add for Review → Submit to App Review**. *(For all subsequent versions `v1.0.1+`, submissions are 100% API-automated!)*

### After v1.0 Approves (1 minute)
- Confirm `ASC_VENDOR_NUMBER` is set in `Irvingwangjr/ug-engine` Secrets (one-time per Apple account).
- Run `scripts/register_growth.py` so the new app appears in `ug-bi-portal`, daily `aso-rank` tracking, and `indie-gcp` 24×7 cloud radar.
- **If shipping Lifetime Non-Consumable IAP**: confirm the Non-Consumable product (`*.pro.lifetime`, e.g. `$29.99 / ¥4,800`) is created & submitted alongside the version in App Store Connect.

### Post-Launch 6-Week Portfolio Discipline (Protect Your Single $99 Apple Account)
- **Day 3 Check**: Check `ug-engine aso-rank` (US / JP / DE) — are target long-tail keywords entering Top 30? If not, iterate title/subtitle/keywords in `v1.0.1`.
- **Week 6 Gate (Guideline 4.3(b))**: Treat apps as cattle, not pets. If an app still has near-zero impressions and $0 revenue after 6 weeks + 1 ASO pass, **remove it from sale** cleanly so your Apple account stays lean and high-reputation.
