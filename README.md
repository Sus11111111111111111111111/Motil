# Motil

An iPhone and iPad app (iOS and iPadOS 17+) for tracking digestion, stool and anal health. SwiftUI. People sign in with Google or an email and password, and Firestore keeps their logs the same on all their devices. Firebase gets basic usage data only from people who turn that on. Apple Health data is never sent.

## Get the IPA

An iPhone app can only be compiled with Apple's Xcode, so pick one:

- **GitHub:** push this folder to a repository. The *Build IPA* workflow runs by itself and attaches `Motil-ipa` and the pictures to the run.
- **A Mac:** run `./scripts/build-ipa.sh`. The file lands in `build/Motil.ipa`. Needs Xcode 26 or later.
- **Straight to your phone:** open `Motil.xcodeproj`, choose your team under *Signing & Capabilities*, change the bundle identifier to your own, connect your iPhone and press Run.

The IPA isn't signed for a device. Sign it with your own certificate, or let a tool such as Sideloadly or AltStore sign it as it installs. Apple Health only works when the provisioning profile includes HealthKit and the signing tool keeps the app's entitlements. Without it, everything else still works.

## Firebase

Download `GoogleService-Info.plist` from the Firebase console. On a Mac, put it in the `Motil` folder. For GitHub builds, paste its contents into a repository secret named `GOOGLE_SERVICE_INFO` (*Settings > Secrets and variables > Actions*). Git ignores the file. Without it the app still works, with Firebase off.

Accounts need the Google and Email/Password providers turned on under *Authentication*, and the rules in `firestore.rules` published under *Firestore > Rules*. They let each person reach only their own records at `users/{uid}/records`, and store them only once their email is confirmed. They also refuse anything that isn't shaped like one of the app's own records. Publish them again after every change to the file.

## Layout

| Folder | What's in it |
|---|---|
| `Motil/Core` | All logic and medical content. Plain Swift, tested with `swift test` |
| `Motil/Services` | Saved data, Apple Health, notifications |
| `Motil/Features` | Screens |
| `Motil/Design` | Colors, components, stool drawings |
| `Motil/Gut` | The rendered gut, 24 frames for adults and 24 for babies |

## Accounts

With the Firebase config in place, people have to sign in before they can use the app: with Google, or with an email and password. A new email account has to open a link in its inbox first, and nothing is stored online before that. Signing in needs a connection once. Settings has *Change email* and *Reset password*, which both work through a link by email, and *Delete my account*, which removes everything stored online. A copy built without the config has no accounts and opens straight away.

## Languages

English and Arabic, right to left. Sentences are written in English in the code as `tr("...")`. The Arabic is in `Motil/Text/Arabic.json`, keyed by the English sentence, with plural forms where a number changes the wording. Anything missing shows in English.

## Baby mode

For children of 2 and under: diapers, feeds, care by age and warning signs. It has its own logs, and follows one child at a time.

## Terms, privacy and consent

Before anything else, people accept the terms of use, agree to their health details being kept, and confirm that Motil isn't a doctor. The texts are in `Motil/Core/Legal.swift`, in English and Arabic. Raise `Legal.version` after an important change, and everyone is asked again. Each acceptance is saved with the person's logs.

The name and contact address shown in the texts come from two optional Info.plist values, `MotilOperator` and `MotilContact`. Add them to the packaged app before sending it out. The texts haven't been checked by a lawyer.

## What the app doesn't do

Motil records, compares and informs. It doesn't say what someone has, and sets no treatment plan. People can switch on conditions a doctor told them about. That keeps the guide close, marks foods to watch and adjusts the stool prediction. Your own list and the baby's are separate, and switching one on never changes the other. Plan steps saved by build 8 and earlier still load, but nothing uses them.

## Where the food is

`Core/Digestion.swift` places each meal in the gut from the time it was eaten and published passage times, and says where its nutrients go. `Core/GutMap.swift` holds the route through the picture, in the same coordinates as the frames. It's an estimate, and the app says so.

## Credits

Icons are from Lucide. Arabic text is set in IBM Plex Sans Arabic. Their licenses are in `Motil/Fonts`.

## Medical content

Conditions, medicines, tips and alert rules are in `Motil/Core`, each with a link in `Sources.swift`. The weekly score, strain estimate and food effects are this app's own formulas and haven't been clinically tested. The app says so on its Sources screen. Have a clinician review the content before giving the app to other people.
