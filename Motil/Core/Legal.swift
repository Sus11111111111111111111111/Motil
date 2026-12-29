import Foundation

/// What someone agreed to, kept as proof with their logs.
struct Consent: Codable, Equatable {
    var version: Int
    var date: Date
    /// A parent or guardian agreed for someone under 18.
    var byGuardian: Bool
    /// The language it was read in.
    var language: String
}

extension AppData {
    var consentList: [Consent] { get { consents ?? [] } set { consents = newValue.isEmpty ? nil : newValue } }
    /// The agreement that counts now. Nil until the current terms have been accepted.
    var consent: Consent? { consentList.last { $0.version >= Legal.version } }
}

/// The terms and the privacy policy. Raise `version` when a change matters to people, and everyone is asked again.
enum Legal {
    static let version = 2
    static var updated: Date { Calendar.app.date(from: DateComponents(year: 2026, month: 12, day: 29, hour: 12)) ?? Date() }

    struct Section: Identifiable, Equatable {
        var title: String
        var text: [String]
        var id: String { title }
    }

    enum Document: String, CaseIterable, Identifiable {
        case terms, privacy
        var id: String { rawValue }
        var title: String { self == .terms ? tr("Terms of use") : tr("Privacy policy") }
        var sections: [Section] { self == .terms ? Legal.terms : Legal.privacy }
    }

    // MARK: Who runs Motil

    /// Filled in from the app's Info.plist when the app is packaged, so nobody's personal details are in the source code.
    static var operatorName: String { own("MotilOperator") ?? tr("the developer of Motil") }
    static var contact: String? { own("MotilContact") }
    private static func own(_ key: String) -> String? {
        (Bundle.main.object(forInfoDictionaryKey: key) as? String).flatMap { $0.trimmingCharacters(in: .whitespaces).isEmpty ? nil : $0 }
    }
    private static var contactLine: String {
        contact.map { tr("Write to \($0). We answer requests about your data within 30 days.") }
            ?? tr("This is a test copy, and its contact address hasn't been added yet. Ask the person who gave you the app.")
    }

    // MARK: Terms

    static var terms: [Section] { [
        Section(title: tr("The agreement"), text: [
            tr("These terms are an agreement between you and \(operatorName), called \u{201C}we\u{201D} here. You accept them by ticking the boxes and tapping Agree. If you don't accept them, please don't use Motil."),
        ]),
        Section(title: tr("Motil is not a doctor"), text: [
            tr("Motil is a diary with general information about digestion. It doesn't diagnose, treat, cure or prevent any disease, and nothing in it is medical advice."),
            tr("Motil isn't registered as a medical device with the Saudi Food and Drug Authority or any other authority."),
            tr("Predictions, scores, the strain number and the picture of where your food is are estimates. They come from typical values and what you enter. The app can't see inside your body, and it can be wrong."),
            tr("The guides describe conditions in general, for people a doctor has already seen. They don't say whether you have one."),
            tr("Always ask a doctor or pharmacist about symptoms and before starting, changing or stopping a medicine. Never wait to get help because of something you read here."),
        ]),
        Section(title: tr("In an emergency"), text: [
            tr("Don't use Motil in an emergency. In Saudi Arabia call 997 for an ambulance. Elsewhere, call your local emergency number."),
            tr("Reminders and alarms can fail, for example when the phone is off or notifications are blocked. Don't rely on them alone for a medicine you can't miss."),
        ]),
        Section(title: tr("Who can use it"), text: [
            tr("You can agree to these terms yourself if you're 18 or older. If you're younger, your parent or guardian has to agree for you and use the app with you."),
            tr("Baby mode is only for the baby's parent or guardian."),
        ]),
        Section(title: tr("Your account"), text: [
            tr("Use your own email, keep your password to yourself, and tell us if you think someone else got in. Protect your phone with a passcode too, because anyone who can open it can open Motil."),
        ]),
        Section(title: tr("Fair use"), text: [
            tr("Don't use Motil to break the law, to enter someone else's health details without their permission, to try to reach other people's accounts, or to copy or sell the app."),
        ]),
        Section(title: tr("What belongs to whom"), text: [
            tr("Your logs are yours. You only let us store them and show them back to you, as the privacy policy explains."),
            tr("The app's name, design and texts belong to us. Some parts, such as fonts and icons, belong to others and are used under their own licenses."),
        ]),
        Section(title: tr("Price"), text: [
            tr("Motil is free right now. If a paid subscription is added later, you'll see what it includes, the full price with VAT, how it renews and how to cancel before you pay. Warning signs and emergency information will stay free."),
            tr("Your rights as a consumer under Saudi law, including any right to cancel and get your money back, stay as they are."),
        ]),
        Section(title: tr("Changes and interruptions"), text: [
            tr("We may improve, change or stop parts of Motil, and it won't always work without interruption. If we ever close it, we'll tell you in the app in good time, so you can save a copy of your logs."),
        ]),
        Section(title: tr("What we're responsible for"), text: [
            tr("We run Motil with reasonable care and are responsible for our duties under the law, including protecting your personal data."),
            tr("As far as the law allows, we aren't responsible for harm that comes from using the app instead of a doctor, from wrong entries, from someone using a password or phone you didn't protect, or from failures at Apple, Google, your network or your device that we couldn't prevent."),
            tr("Nothing in these terms limits responsibility that the law doesn't let us limit, such as for fraud, gross fault, harmful acts, personal data or your rights as a consumer."),
        ]),
        Section(title: tr("Ending the agreement"), text: [
            tr("You can stop at any time and delete your account in Settings. We may close an account that seriously breaks these terms, and we'll tell you first when we can."),
        ]),
        Section(title: tr("If you got Motil from the App Store"), text: [
            tr("This agreement is with us, not with Apple. Apple isn't responsible for the app, its content, support or claims about it. Apple may enforce these terms as a third party that benefits from them. You also confirm that you aren't in a country or on a list the United States government has banned."),
        ]),
        Section(title: tr("Changes to these terms"), text: [
            tr("When something important changes, the app shows you the new terms and asks you to agree again."),
        ]),
        Section(title: tr("Law and disputes"), text: [
            tr("The laws of the Kingdom of Saudi Arabia apply, and its courts decide disputes. If you live elsewhere, you keep the protection your own law doesn't let you give up. Please contact us first, because most problems can be solved that way."),
            tr("These terms exist in Arabic and English. If they ever differ, the Arabic text counts."),
        ]),
        Section(title: tr("Contact"), text: [contactLine]),
    ] }

    // MARK: Privacy

    static var privacy: [Section] { [
        Section(title: tr("Who is responsible"), text: [
            tr("The controller of your data is \(operatorName). This policy follows the Saudi Personal Data Protection Law."),
            contactLine,
        ]),
        Section(title: tr("What we keep"), text: [
            tr("Your account: your email address and an account number. If you use Google, Google confirms who you are. We never see your password."),
            tr("Your health details: stool and toilet visits, symptoms, food, drinks, medicines, conditions you switch on, notes and daily check-ins."),
            tr("About you: age, sex, goals and settings, and a first name if you give one."),
            tr("Your baby, if you add one: birth date, milk, diapers, feeds, conditions and a name if you give one."),
            tr("Technical details: to keep accounts safe, Google also records things such as the internet address and type of device used to sign in."),
            tr("Your agreement: which version you accepted, when, in which language, and whether a guardian accepted."),
            tr("You choose what to log. Without an email and your agreement the app can't work. Names, notes, Apple Health and usage statistics are optional."),
        ]),
        Section(title: tr("Why we use it"), text: [
            tr("Only to run the app for you: to save your logs, keep them the same on your devices, show patterns, estimates and warnings, and remind you. The legal basis is your explicit consent."),
            tr("We don't sell your data, show ads, send marketing or share your logs with insurers, employers or advertisers. The estimates are worked out on your device, and no decision about you is made with them."),
        ]),
        Section(title: tr("Apple Health"), text: [
            tr("If you allow it, Motil reads some Apple Health data to improve its estimates. It stays on your device, isn't sent to us or Google, is never used for ads, and Motil never writes to it."),
        ]),
        Section(title: tr("Usage statistics"), text: [
            tr("They're off unless you turn them on. Then Google Firebase tells us things like how often the app is opened, the device model and the region. They never include your logs. You can turn them off again in Settings."),
        ]),
        Section(title: tr("Where it is and who can see it"), text: [
            tr("Your logs are on your device and in our online database at Google Firebase, which works for us. The database is in Google's data centers in Dammam, Saudi Arabia. Each person can only reach their own logs."),
            tr("The person who runs Motil can technically open the database. That's only done when it's needed to fix a problem, answer your request or follow the law."),
            tr("We hand over data only when the law requires it."),
        ]),
        Section(title: tr("Outside Saudi Arabia"), text: [
            tr("Your sign-in details may be handled outside the Kingdom, including in the United States: your email address, account number and sign-in records. So may usage statistics, if you turn them on."),
            tr("Your logs are stored in Dammam, but Google may still handle some data elsewhere, for example for support or security. Laws there can differ from Saudi law. Google's data protection terms apply. By agreeing, you agree to this transfer."),
        ]),
        Section(title: tr("How long we keep it"), text: [
            tr("As long as you have an account. When you delete a log or your account, it's removed from the online database right away. Google can take up to 180 days to clear its backup copies."),
            tr("Copies on your own devices, in your Apple backups or in files you exported stay until you delete them."),
        ]),
        Section(title: tr("How it's protected"), text: [
            tr("Data is encrypted on its way and in Google's storage. The file on your device can't be read while the device is locked, and you can add a Face ID or passcode lock in Settings. No system is perfectly safe, so use a strong password that you use nowhere else."),
        ]),
        Section(title: tr("If data leaks"), text: [
            tr("If a leak could harm you, we tell the Saudi Data and AI Authority within 72 hours of learning about it, and we tell you without undue delay what happened and what you can do."),
        ]),
        Section(title: tr("Children"), text: [
            tr("A parent or guardian agrees for anyone under 18 and for a baby, and can see, correct or delete that data. When a child becomes an adult, these rights are theirs."),
        ]),
        Section(title: tr("Your rights"), text: [
            tr("You can know what we keep and why, get a copy, correct it, have it deleted and take back your consent."),
            tr("In the app you can do this yourself: edit any log, export everything in Settings, or delete your account."),
            tr("You can also complain to the Saudi Data and AI Authority."),
        ]),
        Section(title: tr("Taking back your consent"), text: [
            tr("Delete your account in Settings. That ends your agreement and removes your data. What was done before stays lawful. Without consent the app can't keep working, because it exists to store these logs."),
        ]),
        Section(title: tr("Changes to this policy"), text: [
            tr("When something important changes, the app shows you the new policy and asks you to agree again."),
        ]),
    ] }

    /// The whole text, to share or print.
    static func plain(_ document: Document) -> String {
        ([document.title, tr("Version \(version), \(updated.shown(date: .long, time: .omitted))"), ""]
            + document.sections.enumerated().flatMap { i, section in ["\(i + 1). \(section.title)"] + section.text + [""] }).joined(separator: "\n")
    }
}
