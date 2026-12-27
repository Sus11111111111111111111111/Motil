# Motil

An iPhone app (iOS 17+) for tracking digestion, stool and anal health. SwiftUI, no accounts, no server, no third-party code.

## Get the IPA

An iPhone app can only be compiled with Apple's Xcode, so pick one:

- **GitHub:** push this folder to a repository. The *Build IPA* workflow runs by itself and attaches `Motil-ipa` and `screenshots` to the run.
- **A Mac:** run `./scripts/build-ipa.sh`. The file lands in `build/Motil.ipa`. Needs Xcode 16 or later.
- **Straight to your phone:** open `Motil.xcodeproj`, choose your team under *Signing & Capabilities*, change the bundle identifier to your own, connect your iPhone and press Run.

The IPA isn't signed for a device. A signing tool such as Sideloadly or AltStore can sign it with your Apple Account as it installs. Apps signed with a free account stop opening after 7 days and need re-signing. If the HealthKit permission is lost in signing, everything except heart rate still works.

## Layout

| Folder | What's in it |
|---|---|
| `Motil/Core` | All logic and medical content. Plain Swift, tested with `swift test` |
| `Motil/Services` | Saved data, Apple Health, notifications |
| `Motil/Features` | Screens |
| `Motil/Design` | Colors, components, stool drawings |

## Medical content

Conditions, medicines, tips and alert rules are in `Motil/Core`, each with a link in `Sources.swift`. The weekly score, strain estimate, food effects and setback rule are this app's own formulas and haven't been clinically tested. The app says so on its Sources screen. Have a clinician review the content before giving the app to other people.
