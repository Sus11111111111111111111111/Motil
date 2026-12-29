import SwiftUI

/// The first page of the app, and again whenever the terms change. Nothing is stored online before someone agrees.
struct ConsentView: View {
    @Environment(AppStore.self) private var store
    @State private var guardian = false
    @State private var terms = false
    @State private var health = false
    @State private var notDoctor = false
    @State private var statistics = UsageStatistics.isOn
    @State private var reading: Legal.Document?

    private var isReady: Bool { terms && health && notDoctor }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                GutPicture(figure: .adult, showsLabel: false).frame(maxHeight: 180).frame(maxWidth: .infinity).padding(.top, -10)
                VStack(alignment: .leading, spacing: 8) {
                    Text(store.data.consentList.isEmpty ? tr("Before you start") : tr("The terms have changed")).font(.app(.largeTitle, .regular)).accessibilityAddTraits(.isHeader)
                    Text(tr("Motil keeps private health details, so it needs your clear permission first.")).foregroundStyle(.muted)
                }
                LanguagePicker()
                Card {
                    VStack(alignment: .leading, spacing: 14) {
                        document(.terms)
                        Hairline()
                        document(.privacy)
                    }
                }
                VStack(alignment: .leading, spacing: 10) {
                    Text(tr("Who is agreeing?")).font(.app(.headline))
                    PillPicker(options: [(false, tr("Me, 18 or older")), (true, tr("A parent or guardian, for someone under 18"))], selection: $guardian)
                }
                Card {
                    VStack(alignment: .leading, spacing: 16) {
                        CheckRow(guardian ? tr("I'm the parent or guardian, and I accept the terms of use for the person who will use Motil.")
                                 : tr("I'm 18 or older and accept the terms of use."), isOn: $terms)
                        Hairline()
                        CheckRow(guardian ? tr("I agree that Motil keeps this person's health details on this device and online in Google Firebase's database in Dammam, and that sign-in details may be handled outside Saudi Arabia, as the privacy policy explains.")
                                 : tr("I agree that Motil keeps my health details on this device and online in Google Firebase's database in Dammam, and that sign-in details may be handled outside Saudi Arabia, as the privacy policy explains."), isOn: $health)
                        Hairline()
                        CheckRow(tr("I understand that Motil isn't a doctor, doesn't diagnose or treat anything, and isn't for emergencies."), isOn: $notDoctor)
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    CheckRow(tr("Optional: share usage statistics, never your logs."), isOn: $statistics).padding(.horizontal, 6)
                    Text(tr("You can take back your consent at any time by deleting your account in Settings.")).font(.app(.footnote)).foregroundStyle(.muted).padding(.horizontal, 6)
                }
                Button(tr("Agree and continue")) { store.agree(byGuardian: guardian, statistics: statistics) }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!isReady)
                    .opacity(isReady ? 1 : 0.35)
                    .frame(maxWidth: .infinity)
                if !isReady { Text(tr("Tick the three boxes to continue.")).font(.app(.footnote)).foregroundStyle(.muted).frame(maxWidth: .infinity) }
            }
            .padding(24)
            .readableWidth(560)
        }
        .debugAnchor()
        .foregroundStyle(Theme.ink)
        .background { Backdrop() }
        // Someone else is agreeing now, so they have to tick for themselves.
        .onChange(of: guardian) { _, _ in terms = false; health = false }
        .sheet(item: $reading) { LegalSheet(document: $0).panelSheet() }
    }

    private func document(_ document: Legal.Document) -> some View {
        Button { reading = document } label: {
            HStack {
                IconText(document.title, icon: document == .terms ? "scroll-text" : "shield", size: 18)
                Spacer()
                ArrowDot()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// A box to tick, with the sentence it stands for. Never ticked in advance.
struct CheckRow: View {
    var text: String
    @Binding var isOn: Bool

    init(_ text: String, isOn: Binding<Bool>) {
        self.text = text
        _isOn = isOn
    }

    var body: some View {
        Button { isOn.toggle() } label: {
            HStack(alignment: .top, spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous).fill(isOn ? Theme.ink : Color.white)
                    RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(isOn ? Theme.ink : Theme.faint, lineWidth: 1.5)
                    if isOn { Icon("check", size: 15).foregroundStyle(.white) }
                }
                .frame(width: 28, height: 28)
                Text(text).font(.app(.subheadline)).multilineTextAlignment(.leading).padding(.top, 3)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: isOn)
    }
}

struct LegalSheet: View {
    @Environment(\.dismiss) private var dismiss
    var document: Legal.Document

    var body: some View {
        NavigationStack { LegalPage(document: document).screen(document.title, trailing: BarAction(title: tr("Done")) { dismiss() }, hasBack: false) }
    }
}

struct LegalPage: View {
    var document: Legal.Document

    var body: some View {
        Page {
            Text(tr("Version \(Legal.version), \(Legal.updated.shown(date: .long, time: .omitted))")).font(.app(.footnote)).foregroundStyle(.muted).padding(.horizontal, 6)
            ForEach(Array(document.sections.enumerated()), id: \.element.id) { i, section in
                VStack(alignment: .leading, spacing: 8) {
                    // Apart, so the number also comes first in Arabic.
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        // The invisible mark puts the dot after the number when read right to left.
                        Text(Language.isArabic ? "\(i + 1).\u{200F}" : "\(i + 1).")
                        Text(section.title)
                    }
                    .font(.app(.headline))
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                    ForEach(section.text, id: \.self) { Text($0).font(.app(.subheadline)) }
                }
                .padding(.horizontal, 6)
                .padding(.top, 6)
            }
            ShareLink(item: Legal.plain(document)) {
                HStack(spacing: 10) {
                    Icon("share", size: 16)
                    Text(tr("Save or print this text"))
                }
            }
            .buttonStyle(QuietButtonStyle())
        }
    }
}

/// Links to both texts, for the sign-in page.
struct LegalLinks: View {
    @State private var reading: Legal.Document?

    var body: some View {
        HStack(spacing: 18) {
            ForEach(Legal.Document.allCases) { document in
                Button { reading = document } label: { Text(document.title).font(.app(.footnote, .medium)).underline().frame(minHeight: 44) }.buttonStyle(.plain)
            }
        }
        .sheet(item: $reading) { LegalSheet(document: $0).panelSheet() }
    }
}

/// Removes the account and everything in it. This also takes back the person's consent.
struct DeleteAccountView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var password = ""
    @State private var isSure = false
    @State private var note: Note?
    @State private var isWorking = false

    private var isReady: Bool { isSure && !isWorking && (!store.cloud.usesPassword || !password.isEmpty) }

    var body: some View {
        NavigationStack {
            Page {
                Text(tr("This deletes your account and every log, medicine, condition and setting in it, for you and your baby. It also ends your consent. Nobody can bring it back.")).padding(.horizontal, 6)
                RowGroup(note: tr("Want to keep your logs? Export them in Settings first. Copies on other devices stay there until you remove the app from them.")) {
                    ValueRow(tr("Account"), store.cloud.email ?? "")
                    if store.cloud.usesPassword { PasswordField(prompt: tr("Your password"), text: $password) }
                    CheckRow(tr("I understand that this can't be undone."), isOn: $isSure)
                }
                if !store.cloud.usesPassword { Text(tr("Google will ask you to confirm that it's you.")).font(.app(.footnote)).foregroundStyle(.muted).padding(.horizontal, 6) }
                if let note { NoteRow(note: note).padding(.horizontal, 6) }
                Button(isWorking ? tr("One moment") : tr("Delete my account")) { delete() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!isReady)
                    .opacity(isReady ? 1 : 0.35)
            }
            .screen(tr("Delete account"), trailing: BarAction(title: tr("Cancel")) { dismiss() }, hasBack: false)
        }
        .interactiveDismissDisabled(isWorking)
    }

    private func delete() {
        isWorking = true
        note = nil
        Task {
            if let problem = await store.deleteAccount(password: password) { note = Note(text: problem) } else { dismiss() }
            isWorking = false
        }
    }
}
