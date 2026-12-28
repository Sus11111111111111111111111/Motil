import SwiftUI
import UIKit

// Motil's own controls. Nothing here uses the look of the system's switches, steppers, bars, pickers or pop-ups.

enum Debug {
    /// Lets the screenshot script show calendars and questions already open. Always off in the real app.
    static var opensRows: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "open")
        #else
        false
        #endif
    }
}

extension View {
    /// Reads in the direction of the person's language, with its dates and numbers.
    func spoken() -> some View {
        environment(\.layoutDirection, Language.isArabic ? .rightToLeft : .leftToRight)
            .environment(\.locale, Language.locale)
    }

    /// Scales, charts and drawings of the body run left to right in every language.
    func scaleDirection() -> some View { environment(\.layoutDirection, .leftToRight) }
}

// MARK: - Icons

/// An icon from the Lucide set in the asset catalog. It takes the color of the text around it and grows with it.
struct Icon: View {
    var name: String
    var size: CGFloat
    /// Points the other way in a right-to-left language.
    var turns: Bool
    @ScaledMetric(relativeTo: .subheadline) private var scale: CGFloat = 1

    init(_ name: String, size: CGFloat = 18, turns: Bool = false) {
        self.name = name
        self.size = size
        self.turns = turns || name.hasPrefix("chevron-") || name == "undo-2" || name == "log-out"
    }

    var body: some View {
        Image("icon-" + name)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size * scale, height: size * scale)
            .flipsForRightToLeftLayoutDirection(turns)
            .accessibilityHidden(true)
    }
}

struct IconText: View {
    var text: String
    var icon: String
    var size: CGFloat = 16

    init(_ text: String, icon: String, size: CGFloat = 16) {
        self.text = text
        self.icon = icon
        self.size = size
    }

    var body: some View {
        HStack(spacing: 8) {
            Icon(icon, size: size)
            Text(text)
        }
    }
}

struct Hairline: View {
    var body: some View { Rectangle().fill(Theme.hairline).frame(height: 1).accessibilityHidden(true) }
}

// MARK: - Screens

struct BarAction {
    var title: String
    var isEnabled = true
    var action: () -> Void
}

extension View {
    /// Motil's own bar: a round back or close button, the title, and at most one action.
    func screen(_ title: String, leading: BarAction? = nil, trailing: BarAction? = nil, closes: Bool = false, hasBack: Bool = true) -> some View {
        modifier(ScreenBar(title: title, leading: leading, trailing: trailing, closes: closes, hasBack: hasBack))
    }

    /// The panel that slides up over a page. Measures itself, so its contents fit the panel and not the window.
    func panelSheet() -> some View {
        WindowReader { self }
            .spoken()
            .presentationCornerRadius(36)
            .presentationDragIndicator(.hidden)
            .presentationBackground(Theme.canvas)
    }
}

private struct ScreenBar: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.layout) private var layout
    var title: String
    var leading: BarAction?
    var trailing: BarAction?
    var closes: Bool
    var hasBack: Bool

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .top, spacing: 0) { bar }
            .toolbar(.hidden, for: .navigationBar)
    }

    private var bar: some View {
        HStack(spacing: 10) {
            Group {
                if let leading {
                    Button(leading.title, action: leading.action).buttonStyle(BarButtonStyle()).disabled(!leading.isEnabled)
                } else if hasBack {
                    Button { dismiss() } label: {
                        Icon(closes ? "x" : "chevron-left", size: 18)
                            .foregroundStyle(Theme.ink)
                            .frame(width: 44, height: 44)
                            .background(Color.white.opacity(0.94), in: Circle())
                            .overlay(Circle().strokeBorder(Theme.hairline, lineWidth: 1))
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(closes ? tr("Close") : tr("Back"))
                }
            }
            .frame(minWidth: 72, alignment: .leading)
            Text(title)
                .font(.app(.headline))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
            Group {
                if let trailing {
                    Button(trailing.title, action: trailing.action).buttonStyle(BarButtonStyle(dark: true)).disabled(!trailing.isEnabled)
                }
            }
            .frame(minWidth: 72, alignment: .trailing)
        }
        .padding(.horizontal, layout.margin)
        .padding(.top, 12)
        .padding(.bottom, 14)
        .background {
            LinearGradient(stops: [
                Gradient.Stop(color: Theme.canvas, location: 0),
                Gradient.Stop(color: Theme.canvas.opacity(0.92), location: 0.7),
                Gradient.Stop(color: Theme.canvas.opacity(0), location: 1),
            ], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea(edges: .top)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

private struct BarButtonStyle: ButtonStyle {
    var dark = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.app(.footnote, .semibold))
            .foregroundStyle(dark ? Color.white : Theme.ink)
            .lineLimit(1)
            .padding(.horizontal, 18)
            .frame(minHeight: 44)
            .background(dark ? Theme.ink : Color.white.opacity(0.94), in: Capsule())
            .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: dark ? 0 : 1))
            .contentShape(Capsule())
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.35)
    }
}

#if os(iOS)
/// Hiding the system bar also switches off swiping back from the left edge. This keeps it.
extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool { viewControllers.count > 1 }
}
#endif

// MARK: - Questions

struct DialogAction: Identifiable {
    var title: String
    var destructive = false
    var action: () -> Void
    var id: String { title }
}

extension View {
    /// A question that has to be answered before going on. Put it on the outermost view of a screen, so it covers everything.
    func dialog(_ title: String, isPresented: Binding<Bool>, message: String = "", cancel: String = tr("Cancel"), actions: [DialogAction] = []) -> some View {
        overlay {
            ZStack {
                if isPresented.wrappedValue {
                    DialogPanel(title: title, message: message, cancel: cancel, actions: actions) { isPresented.wrappedValue = false }
                        .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.2), value: isPresented.wrappedValue)
        }
    }
}

private struct DialogPanel: View {
    var title: String
    var message: String
    var cancel: String
    var actions: [DialogAction]
    var close: () -> Void

    var body: some View {
        ZStack {
            Theme.ink.opacity(0.42).ignoresSafeArea().onTapGesture(perform: close).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(title).font(.app(.title2)).accessibilityAddTraits(.isHeader)
                    if !message.isEmpty { Text(message).font(.app(.subheadline)).foregroundStyle(.muted) }
                }
                VStack(spacing: 10) {
                    ForEach(actions) { item in
                        Button(item.title) {
                            close()
                            item.action()
                        }
                        .buttonStyle(DialogButtonStyle(fill: item.destructive ? Theme.bad : Theme.ink, text: .white))
                    }
                    Button(cancel, action: close).buttonStyle(DialogButtonStyle(fill: Theme.raised, text: Theme.ink))
                }
            }
            .foregroundStyle(Theme.ink)
            .padding(24)
            .frame(maxWidth: 420)
            .panel(32, fill: Theme.card)
            .padding(24)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
            .accessibilityAction(.escape, close)
        }
    }
}

private struct DialogButtonStyle: ButtonStyle {
    var fill: Color
    var text: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.app(.subheadline, .semibold))
            .foregroundStyle(text)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(fill, in: Capsule())
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

// MARK: - Groups and rows

/// A titled card of rows, with an optional note under it.
struct RowGroup<Content: View>: View {
    var title: String
    var note: String
    @ViewBuilder var content: Content

    init(_ title: String = "", note: String = "", @ViewBuilder content: () -> Content) {
        self.title = title
        self.note = note
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !title.isEmpty { Text(title).font(.app(.title3)).padding(.horizontal, 6).padding(.top, 8).accessibilityAddTraits(.isHeader) }
            Card { VStack(alignment: .leading, spacing: 14) { content } }
            if !note.isEmpty { Text(note).font(.app(.footnote)).foregroundStyle(.muted).padding(.horizontal, 6) }
        }
    }
}

struct ValueRow: View {
    var title: String
    var value: String

    init(_ title: String, _ value: String) {
        self.title = title
        self.value = value
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(title)
            Spacer(minLength: 0)
            Text(value).foregroundStyle(.muted).multilineTextAlignment(.trailing)
        }
        .frame(minHeight: 32)
        .accessibilityElement(children: .combine)
    }
}

/// A row that does something, in plain text.
struct ActionRow: View {
    var title: String
    var icon: String
    var tint: Color
    var action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    init(_ title: String, icon: String, tint: Color = Theme.ink, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.tint = tint
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Icon(icon, size: 18)
                Text(title).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .foregroundStyle(tint)
            .frame(minHeight: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.4)
    }
}

struct SwitchRow: View {
    var title: String
    @Binding var isOn: Bool
    @Environment(\.isEnabled) private var isEnabled

    init(_ title: String, isOn: Binding<Bool>) {
        self.title = title
        _isOn = isOn
    }

    var body: some View {
        Button { isOn.toggle() } label: {
            HStack(spacing: 12) {
                Text(title).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                ZStack {
                    Capsule().fill(isOn ? AnyShapeStyle(LinearGradient(colors: Spectrum.deep, startPoint: .leading, endPoint: .trailing)) : AnyShapeStyle(Theme.track))
                    Circle().fill(Color.white)
                        .shadow(color: Theme.ink.opacity(0.18), radius: 3, y: 1)
                        .frame(width: 22, height: 22)
                        .offset(x: isOn ? 11 : -11)
                }
                .frame(width: 50, height: 28)
                .animation(.easeOut(duration: 0.18), value: isOn)
            }
            .frame(minHeight: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.4)
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(isOn ? tr("On") : tr("Off"))
        .accessibilityAddTraits(.isToggle)
        .accessibilityAction { isOn.toggle() }
    }
}

/// A name, a value and two round buttons. Holding a button keeps going.
struct StepRow<Value: Comparable & AdditiveArithmetic>: View {
    var title: String
    var text: String
    @Binding var value: Value
    var range: ClosedRange<Value>
    var step: Value

    init(_ title: String, text: String, value: Binding<Value>, in range: ClosedRange<Value>, step: Value) {
        self.title = title
        self.text = text
        _value = value
        self.range = range
        self.step = step
    }

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.app(.footnote)).foregroundStyle(.muted)
                Text(text).font(.app(.title3)).monospacedDigit()
            }
            Spacer(minLength: 0)
            round("minus", enabled: value > range.lowerBound) { lower() }
            round("plus", enabled: value < range.upperBound) { raise() }
        }
        .frame(minHeight: 48)
        .sensoryFeedback(.selection, trigger: text)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(text)
        .accessibilityAdjustableAction { direction in
            if direction == .increment { raise() } else { lower() }
        }
    }

    private func lower() { value = max(range.lowerBound, value - step) }
    private func raise() { value = min(range.upperBound, value + step) }

    private func round(_ icon: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) { RoundStep(icon: icon) }
            .buttonStyle(.plain)
            .buttonRepeatBehavior(.enabled)
            .disabled(!enabled)
            .opacity(enabled ? 1 : 0.35)
    }
}

private struct RoundStep: View {
    var icon: String
    var body: some View {
        Icon(icon, size: 16)
            .foregroundStyle(Theme.ink)
            .frame(width: 44, height: 44)
            .background(Theme.raised, in: Circle())
            .overlay(Circle().strokeBorder(Theme.hairline, lineWidth: 1))
            .contentShape(Circle())
    }
}

/// One choice from a short list. The row opens to show the answers.
struct ChoiceRow<Value: Hashable>: View {
    var title: String
    var options: [(value: Value, title: String)]
    @Binding var selection: Value
    @State private var isOpen = false

    init(_ title: String, options: [(value: Value, title: String)], selection: Binding<Value>) {
        self.title = title
        self.options = options
        _selection = selection
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            OpenRow(title: title, value: options.first { $0.value == selection }?.title ?? "", isOpen: $isOpen)
            if isOpen {
                FlowLayout {
                    ForEach(options, id: \.value) { option in
                        Chip(title: option.title, selected: option.value == selection) {
                            selection = option.value
                            withAnimation(.easeOut(duration: 0.2)) { isOpen = false }
                        }
                    }
                }
            }
        }
    }
}

private struct OpenRow: View {
    var title: String
    var value: String
    @Binding var isOpen: Bool

    var body: some View {
        Button { withAnimation(.easeOut(duration: 0.2)) { isOpen.toggle() } } label: {
            HStack(spacing: 12) {
                Text(title).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Text(value)
                    .font(.mono(12, medium: true))
                    .foregroundStyle(isOpen ? Color.white : Theme.ink)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 36)
                    .background(isOpen ? Theme.ink : Theme.raised, in: Capsule())
                    .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: isOpen ? 0 : 1))
            }
            .frame(minHeight: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(value)
        .accessibilityHint(isOpen ? tr("Closes the choices") : tr("Shows the choices"))
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Text

struct InputField: View {
    var prompt: String
    @Binding var text: String
    var icon: String?
    var lines: Int

    init(_ prompt: String, text: Binding<String>, icon: String? = nil, lines: Int = 1) {
        self.prompt = prompt
        _text = text
        self.icon = icon
        self.lines = lines
    }

    var body: some View {
        HStack(spacing: 10) {
            if let icon { Icon(icon, size: 17).foregroundStyle(.muted) }
            TextField("", text: $text, prompt: Text(prompt).foregroundStyle(Theme.faint), axis: lines > 1 ? .vertical : .horizontal)
                .textFieldStyle(.plain)
                .lineLimit(1...max(1, lines))
                .tint(Theme.coral)
                .accessibilityLabel(prompt)
            if icon != nil && !text.isEmpty {
                Button { text = "" } label: { Icon("x", size: 15).foregroundStyle(.muted).frame(width: 32, height: 32) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tr("Clear"))
            }
        }
        .fieldBox()
    }
}

extension View {
    /// The rounded box around anything people type in.
    func fieldBox() -> some View {
        font(.app(.body))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: 50)
            .background(Theme.raised, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
    }
}

// MARK: - Dials

/// A number on a ruler that slides under a marker, like the scale of an instrument.
struct Ruler: View {
    var title: String
    @Binding var value: Int
    var range: ClosedRange<Int>
    var numeral: CGFloat = 44
    var label: (Int) -> String = { "\($0)" }
    /// Where the ruler is while a finger moves it. Nil when it rests on the value.
    @State private var position: Double?
    @State private var origin: Double?

    private let spacing: CGFloat = 12

    var body: some View {
        VStack(spacing: 4) {
            HStack {
                step("minus", by: -1)
                Text(label(value)).font(.numeral(numeral)).monospacedDigit().tracking(Typeface.tracking(-1)).lineLimit(1).minimumScaleFactor(0.5).frame(maxWidth: .infinity)
                step("plus", by: 1)
            }
            .scaleDirection()
            scale
                .scaleDirection()
                .frame(height: 46)
                .contentShape(Rectangle())
                .simultaneousGesture(slide)
        }
        .sensoryFeedback(.selection, trigger: value)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(label(value))
        .accessibilityAdjustableAction { set(Double(value) + ($0 == .increment ? 1 : -1)) }
    }

    private var scale: some View {
        let shown = position ?? Double(value)
        return Canvas { context, size in
            let middle = size.width / 2
            for mark in range {
                let x = middle + (CGFloat(mark) - CGFloat(shown)) * spacing
                guard x > -2 && x < size.width + 2 else { continue }
                let height: CGFloat = mark % 10 == 0 ? 26 : (mark % 5 == 0 ? 19 : 11)
                let fade = 1 - min(1, abs(x - middle) / middle)
                var line = Path()
                line.move(to: CGPoint(x: x, y: size.height - height))
                line.addLine(to: CGPoint(x: x, y: size.height))
                context.stroke(line, with: .color(Theme.ink.opacity(0.1 + 0.5 * Double(fade))), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
            }
            var marker = Path()
            marker.move(to: CGPoint(x: middle, y: 6))
            marker.addLine(to: CGPoint(x: middle, y: size.height))
            context.stroke(marker, with: .color(Theme.coral), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
            context.fill(Path(ellipseIn: CGRect(x: middle - 4, y: 2, width: 8, height: 8)), with: .color(Theme.coral))
        }
    }

    private var slide: some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { drag in
                if origin == nil {
                    // An up or down swipe is meant for the page.
                    guard abs(drag.translation.width) > abs(drag.translation.height) else { return }
                    origin = Double(value)
                }
                guard let origin else { return }
                let new = clamp(origin - Double(drag.translation.width / spacing))
                position = new
                value = Int(new.rounded())
            }
            .onEnded { drag in
                if let origin { set(origin - Double(drag.predictedEndTranslation.width / spacing)) }
                origin = nil
                position = nil
            }
    }

    private func step(_ icon: String, by amount: Int) -> some View {
        Button { set(Double(value + amount)) } label: { RoundStep(icon: icon) }.buttonStyle(.plain).buttonRepeatBehavior(.enabled)
    }

    private func set(_ new: Double) { value = Int(clamp(new).rounded()) }
    private func clamp(_ new: Double) -> Double { min(Double(range.upperBound), max(Double(range.lowerBound), new)) }
}

/// Zero to ten as rising bars. Tap one, or slide across.
struct ScaleSlider: View {
    var title: String
    @Binding var value: Int
    var low: String
    var high: String
    @State private var isSliding = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title).font(.app(.headline))
                Spacer()
                BigNumber(value: "\(value)", unit: "/10", size: 24)
            }
            GeometryReader { geo in
                HStack(alignment: .bottom, spacing: 5) {
                    ForEach(0...10, id: \.self) { mark in
                        Capsule()
                            .fill(mark <= value && value > 0 ? AnyShapeStyle(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
                                  : AnyShapeStyle(mark == value ? Theme.ink : Theme.track))
                            .frame(height: 12 + CGFloat(mark) * 3)
                            .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: geo.size.height, alignment: .bottom)
                .contentShape(Rectangle())
                .onTapGesture { point in value = mark(at: point.x, width: geo.size.width) }
                .simultaneousGesture(
                    DragGesture(minimumDistance: 6)
                        .onChanged { drag in
                            if !isSliding {
                                guard abs(drag.translation.width) > abs(drag.translation.height) else { return }
                                isSliding = true
                            }
                            value = mark(at: drag.location.x, width: geo.size.width)
                        }
                        .onEnded { _ in isSliding = false })
            }
            .frame(height: 48)
            .scaleDirection()
            HStack {
                Text(low)
                Spacer()
                Text(high)
            }
            .font(.mono(11))
            .foregroundStyle(.muted)
            .scaleDirection()
        }
        .sensoryFeedback(.selection, trigger: value)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(tr("\(value) out of 10"))
        .accessibilityAdjustableAction { value = min(10, max(0, value + ($0 == .increment ? 1 : -1))) }
    }

    private var colors: [Color] { value >= 7 ? Spectrum.hot : Spectrum.sky }

    private func mark(at x: CGFloat, width: CGFloat) -> Int { min(10, max(0, Int(x / max(1, width) * 11))) }
}

// MARK: - Dates

/// A date, a time or both. The row opens into Motil's own calendar and rulers.
struct DateRow: View {
    enum Parts { case date, time, both }

    var title: String
    @Binding var date: Date
    var parts: Parts
    var earliest: Date
    var latest: Date
    @State private var isOpen = Debug.opensRows

    init(_ title: String, date: Binding<Date>, parts: Parts = .date, from earliest: Date = .distantPast, to latest: Date = .distantFuture) {
        self.title = title
        _date = date
        self.parts = parts
        self.earliest = earliest
        self.latest = latest
    }

    var body: some View {
        VStack(spacing: 14) {
            OpenRow(title: title, value: text, isOpen: $isOpen)
            if isOpen {
                if parts != .time { MonthView(date: limited, earliest: earliest, latest: latest) }
                if parts != .date {
                    Ruler(title: tr("Hour"), value: part(.hour), range: 0...23, numeral: 30) { ClockTime(hour: $0, minute: 0).date.formatted(Language.dates.hour()) }
                    Ruler(title: tr("Minute"), value: part(.minute), range: 0...59, numeral: 30) { tr("\(String(format: "%02d", $0)) min") }
                }
            }
        }
    }

    private var text: String {
        switch parts {
        case .date: return date.shown(date: .abbreviated, time: .omitted)
        case .time: return date.shown(date: .omitted, time: .shortened)
        case .both: return date.formatted(Language.dates.month(.abbreviated).day().hour().minute())
        }
    }

    private var limited: Binding<Date> {
        Binding(get: { date }, set: { date = min(latest, max(earliest, $0)) })
    }

    private func part(_ unit: Calendar.Component) -> Binding<Int> {
        Binding(get: { Calendar.app.component(unit, from: date) }, set: { new in
            let calendar = Calendar.app
            let hour = unit == .hour ? new : calendar.component(.hour, from: date)
            let minute = unit == .minute ? new : calendar.component(.minute, from: date)
            if let changed = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: date) { limited.wrappedValue = changed }
        })
    }
}

private struct MonthView: View {
    @Binding var date: Date
    var earliest: Date
    var latest: Date
    @State private var shown: Date?

    var body: some View {
        let calendar = Calendar.app
        let month = shown ?? date
        let first = Month.start(of: month)
        VStack(spacing: 10) {
            HStack {
                turn("chevron-left", tr("Previous month"), by: -1, enabled: first > earliest)
                Text(month.formatted(Language.dates.month(.wide).year())).font(.app(.headline)).frame(maxWidth: .infinity)
                turn("chevron-right", tr("Next month"), by: 1, enabled: Month.adding(1, to: first) <= latest)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 4) {
                ForEach(Array(Month.weekdays().enumerated()), id: \.offset) { _, name in
                    Text(name).font(.mono(11)).foregroundStyle(.muted).frame(height: 24).accessibilityHidden(true)
                }
                ForEach(Array(Month.cells(of: month).enumerated()), id: \.offset) { _, day in
                    if let day { cell(day, calendar) } else { Color.clear.frame(height: 40) }
                }
            }
        }
        .padding(14)
        .background(Theme.raised.opacity(0.7), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func cell(_ day: Date, _ calendar: Calendar) -> some View {
        let isOn = calendar.isDate(day, inSameDayAs: date)
        let isAllowed = day <= latest && Day.adding(1, to: day) > earliest
        return Button { date = Month.moving(date, to: day) } label: {
            Text("\(calendar.component(.day, from: day))")
                .font(.app(.subheadline, isOn ? .semibold : .medium))
                .foregroundStyle(isOn ? Color.white : Theme.ink)
                .frame(width: 38, height: 38)
                .background(isOn ? Theme.ink : Color.clear, in: Circle())
                .overlay(Circle().strokeBorder(calendar.isDateInToday(day) && !isOn ? Theme.coral : Color.clear, lineWidth: 1.4))
                .frame(maxWidth: .infinity, minHeight: 40)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isAllowed)
        .opacity(isAllowed ? 1 : 0.28)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityLabel(day.shown(date: .complete, time: .omitted))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func turn(_ icon: String, _ name: String, by months: Int, enabled: Bool) -> some View {
        Button { shown = Month.adding(months, to: Month.start(of: shown ?? date)) } label: {
            Icon(icon, size: 16).frame(width: 44, height: 40).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.28)
        .accessibilityLabel(name)
    }
}
