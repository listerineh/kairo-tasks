# Release

| | |
| --- | --- |
| **Purpose** | Versioning, the Android and iOS pipelines, and installing builds on a device |
| **Audience** | The owner, anyone cutting a release |
| **Last reviewed** | 2026-12-30, V 02.10.02 |

## Versioning

- The latest `CHANGELOG.md` entry is the version of record, written as `V xx.yy.zz`: major, then feature, then change ([ADR 0008](../adr/0008-conventional-commits-and-changelog.md)).
- `pubspec.yaml` carries the same version as `x.y.z+N`. The build number `N` goes up for every store upload.
- A release is a git tag `vX.Y.Z+N` on `main`. Pushing it starts both pipelines.

```bash
git tag v2.8.0+127
git push origin v2.8.0+127
```

## Before tagging

1. `flutter analyze` reports no issues and `flutter test` passes; goldens reviewed.
2. Pending migrations are applied to production ([migrations](migrations.md)) and Edge Functions are deployed.
3. The changelog entry is complete and `pubspec.yaml` matches it.

## Pipelines

| Workflow | Builds | Publishes to |
| --- | --- | --- |
| `.github/workflows/release.yml` | Signed APK and AAB (Flutter 3.47.1) | A GitHub Release (APK for testers, AAB for Google Play) |
| `.github/workflows/release_ios.yml` | Archive signed with cloud-managed certificates | TestFlight, through App Store Connect |

### Repository secrets

| Secret | Workflow | Contents |
| --- | --- | --- |
| `ENV_FILE_BASE64` | Both | Base64 of `.env` |
| `GOOGLE_SERVICES_JSON_BASE64` | Android | Base64 of `android/app/google-services.json` |
| `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD` | Android | Upload keystore (debug signing is used if missing) |
| `GOOGLE_SERVICE_INFO_PLIST_BASE64` | iOS | Base64 of `ios/Runner/GoogleService-Info.plist` |
| `ASC_KEY_P8_BASE64`, `ASC_KEY_ID`, `ASC_ISSUER_ID` | iOS | App Store Connect team API key (Admin) |
| `IOS_TEAM_ID` | iOS | Team ID of the paid program |

No certificate, profile or key file lives in the repository.

## Android

The AAB from the GitHub Release is uploaded to the Play Console by hand (internal testing, then production). Store copy and answers are in [store listing](../product/store-listing.md); first-time console steps are in the [launch checklist](launch-checklist.md).

Local builds:

```bash
flutter build apk --release --dart-define-from-file=.env
flutter build appbundle --release --dart-define-from-file=.env
```

## iOS

### How an iOS release works

1. Push a tag `vX.Y.Z+N` (the build number `N` must be new for every upload).
2. `.github/workflows/release_ios.yml` builds the app with Flutter 3.47.1, archives it with Xcode and uploads it to App Store Connect.
3. Signing is automatic: an App Store Connect API key lets Xcode use cloud-managed certificates and profiles, so no `.p12` or `.mobileprovision` lives in the secrets.
4. After Apple processes the build (usually 10–30 minutes), it appears in TestFlight on your iPhone. TestFlight builds last 90 days.

## iOS one-time setup

### 1. Team ID in the project

The paid program creates a new team, different from the "(Personal Team)". Find its Team ID in **developer.apple.com/account → Membership details** and set `DEVELOPMENT_TEAM` to it in `ios/Runner.xcodeproj/project.pbxproj` (three build configurations). In Xcode → Settings → Accounts, the new team should appear next to the personal one.

### 2. App ID capabilities (portal)

developer.apple.com → Certificates, Identifiers & Profiles → Identifiers → `com.kairotasks.kairotasks`:

- **Push Notifications**: on.
- **Sign in with Apple**: on, as a primary App ID.

Building once with Xcode's automatic signing usually turns these on for you, because the project's `Runner.entitlements` asks for them.

### 3. The app in App Store Connect (portal)

appstoreconnect.apple.com → Apps → **+ New App**: platform iOS, name Kairo (or the closest available), primary language Spanish, bundle ID `com.kairotasks.kairotasks`, SKU `kairo`. TestFlight only needs this record; no screenshots or review yet.

### 4. App Store Connect API key (portal)

The first time, the Account Holder has to turn on API access: App Store Connect → Users and Access → **Integrations** (App Store Connect API is selected) → **Request Access** → accept the terms → Submit. Apple reviews it; it is often approved at once, but it can take a while. Until then there is no **Team Keys** tab.

Once access is approved, Users and Access → **Integrations → App Store Connect API** → **Team Keys** → **Generate API Key** (or **+** if there is one already). Use a team key, not the individual key under Edit Profile: Xcode's cloud signing needs the Issuer ID and the Admin role, which only team keys have.

- Name: `GitHub Actions`
- Access: **Admin** (cloud-managed distribution signing needs it).

Download `AuthKey_<KEY_ID>.p8` (Apple lets you download it **once**). Note the **Key ID** and the **Issuer ID** shown above the list.

### 5. GitHub secrets

From the folder where the `.p8` is:

```bash
base64 -i AuthKey_XXXXXXXXXX.p8 | gh secret set ASC_KEY_P8_BASE64 --repo listerineh/kairo-tasks
gh secret set ASC_KEY_ID --repo listerineh/kairo-tasks --body XXXXXXXXXX
gh secret set ASC_ISSUER_ID --repo listerineh/kairo-tasks --body xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
gh secret set IOS_TEAM_ID --repo listerineh/kairo-tasks --body YOURTEAMID
```

Keep the `.p8` somewhere safe (a password manager) and out of the repository.

The old secrets `IOS_P12_CERTIFICATE`, `IOS_P12_PASSWORD`, `IOS_PROVISIONING_PROFILE_BASE64` and `IOS_PROVISIONING_NAME` are no longer used.

### 6. Push notifications: APNs key in Firebase (portal)

1. developer.apple.com → Keys → **+** → name `Kairo APNs`, check **Apple Push Notifications service (APNs)** → download `AuthKey_<KEY_ID>.p8` (once).
2. Firebase console → project `kairotasks` → Project settings → **Cloud Messaging** → Apple app configuration → **APNs Authentication Key** → upload the `.p8` with its Key ID and your Team ID.

Firebase then delivers the pushes that the `push` Edge Function sends to iOS devices.

### 7. Sign in with Apple in Supabase (portal)

Supabase → kairo-db → Authentication → Sign In / Providers → **Apple** → enable, and set **Client IDs** to `com.kairotasks.kairotasks`. The app uses the native flow (an ID token from the device), so the secret key and Services ID are not needed for iOS.

### Check an iOS release

1. Push a tag (`vX.Y.Z+N`) and watch **Actions → Release iOS to TestFlight**.
2. In App Store Connect → TestFlight, the build appears as "Processing", then "Ready to Test". Answer the export compliance question (the app only uses standard HTTPS: "None of the algorithms mentioned above").
3. Install **TestFlight** on the iPhone and accept the invitation (internal testers: add yourself under App Store Connect → Users).
4. In the app: sign in with Apple, and share a task with a friend to receive a push.

### iOS troubleshooting

- **"No Account for Team" / "No signing certificate"** in the workflow: the API key is not Admin, or `IOS_TEAM_ID` is the personal team.
- **"Personal development teams do not support the Push Notifications capability"** locally: `DEVELOPMENT_TEAM` still points to the personal team (step 1).
- **"The bundle version must be higher"** on upload: the tag reused a build number; bump `N` in `pubspec.yaml` and tag again.

## Installing a local build on an iPhone

For a release build on a USB-connected iPhone without TestFlight (needs `ios-deploy` and a signing team in Xcode):

```bash
flutter build ios --release --dart-define-from-file=.env
flutter devices
ios-deploy --bundle build/ios/iphoneos/Runner.app --id <DEVICE_UDID> --nostart --no-wifi
```

`--nostart` installs without launching, so Xcode's `DeveloperDiskImage` is not needed. If the app does not open, trust the developer profile in Settings → General → VPN & Device Management. With free provisioning, the certificate expires every 7 days.
