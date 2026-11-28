# Baseline Spec: LapPulse (`v1.0.0`)

- **Bundle ID**: `com.irvingwangjr.lappulse`
- **SKU**: `lappulse-ios-001`
- **Privacy Architecture**: 100% on-device SwiftData storage, zero sign-in, Data Not Collected (`PrivacyInfo.xcprivacy` + `ITSAppUsesNonExemptEncryption=NO`).
- **Monetization**: StoreKit 2 Freemium (up to 5 items free; Pro Monthly `com.irvingwangjr.lappulse.pro.monthly` + Pro Yearly `com.irvingwangjr.lappulse.pro.yearly` with free trial).
- **Mandatory Localization Standard**: Full cultural transcreation parity across `en`, `zh-Hans`, `ja`, `de`, `es` (both in-app `.lproj` and App Store `fastlane/metadata.json`).
