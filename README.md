# Motil

An iPhone and iPad app (iOS and iPadOS 17+) for tracking digestion, stool and anal health. SwiftUI, no account needed. Signing in with Google is optional and syncs logs between devices through Firestore. Firebase also gets basic usage data. Apple Health data is never sent.

## Get the IPA

An iPhone app can only be compiled with Apple's Xcode, so pick one:

- **GitHub:** push this folder to a repository. The *Build IPA* workflow runs by itself and attaches `Motil-ipa` and `screenshots` to the run.
- **A Mac:** run `./scripts/build-ipa.sh`. The file lands in `build/Motil.ipa`. Needs Xcode 26 or later.
- **Straight to your phone:** open `Motil.xcodeproj`, choose your team under *Signing & Capabilities*, change the bundle identifier to your own, connect your iPhone and press Run.

The IPA isn't signed for a device. Sign it with your own certificate, or let a tool such as Sideloadly or AltStore sign it as it installs. Apple Health only works when the provisioning profile includes HealthKit and the signing tool keeps the app's entitlements. Without it, everything else still works.

## Firebase

Download `GoogleService-Info.plist` from the Firebase console. On a Mac, put it in the `Motil` folder. For GitHub builds, paste its contents into a repository secret named `GOOGLE_SERVICE_INFO` (*Settings > Secrets and variables > Actions*). Git ignores the file. Without it the app still works, with Firebase off.

Syncing needs the Google provider turned on under *Authentication*, and the rules in `firestore.rules` published under *Firestore > Rules*. They let each person reach only their own records at `users/{uid}/records`.

## Layout

| Folder | What's in it |
|---|---|
| `Motil/Core` | All logic and medical content. Plain Swift, tested with `swift test` |
| `Motil/Services` | Saved data, Apple Health, notifications |
| `Motil/Features` | Screens |
| `Motil/Design` | Colors, components, stool drawings |

## Medical content

Conditions, medicines, tips and alert rules are in `Motil/Core`, each with a link in `Sources.swift`. The weekly score, strain estimate, food effects and setback rule are this app's own formulas and haven't been clinically tested. The app says so on its Sources screen. Have a clinician review the content before giving the app to other people.
