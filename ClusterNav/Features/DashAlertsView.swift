import RideCore
import SwiftUI

/// Alerts on the dash and in the helmet, with a parked test of the one thing that isn't proven: text.
struct DashAlertsView: View {
    @Environment(AppModel.self) private var model
    @State private var tested: String?

    static let samples = ["WA: TEST", "PHONE 15%", "CHARGING 40%"]

    private var blocked: String? {
        if let reason = model.diagnosticsLockReason { return reason }
        guard model.bike.state.isReady else { return "Connect to the bike first." }
        return model.statusProfile == nil ? "Turn on Phone battery and network on the dashboard first." : nil
    }

    var body: some View {
        @Bindable var alerts = model.alerts
        List {
            Group {
                Section {
                    if let blocked {
                        Label(blocked, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                            .accessibilityIdentifier("alertTestBlocked")
                    }
                    Picker("Call icon with the text", selection: $alerts.icon) {
                        Text("None").tag(NoticeIcon.none)
                        Text("Steady").tag(NoticeIcon.steady)
                        Text("Blinking").tag(NoticeIcon.blinking)
                    }
                    .onChange(of: alerts.icon) { tested = nil }
                    .accessibilityIdentifier("alertIconPicker")
                    ForEach(Self.samples, id: \.self) { sample in
                        Button {
                            model.testDashText(sample)
                            tested = sample
                        } label: {
                            LabeledContent(sample) { if tested == sample { Text("Sent") } }
                        }
                        .disabled(blocked != nil)
                        .accessibilityIdentifier("alertTest-\(sample)")
                    }
                    Toggle("Show text on the dash", isOn: $alerts.showsText)
                        .accessibilityIdentifier("alertTextToggle")
                } header: {
                    Text("1. Try it parked")
                } footer: {
                    Text("Ignition on, engine off. The dash has room for words only where a caller's name goes, so an alert looks like a call to it. Choose None, tap WA: TEST and watch for six seconds. If no words appear, try Steady, then Blinking. Keep the first one that shows the words and then clears them, and turn on Show text on the dash.")
                }

                Section {
                    Toggle("WhatsApp messages", isOn: $alerts.messages)
                    ForEach(Array(Self.steps.enumerated()), id: \.offset) { index, step in
                        Label(step, systemImage: "\(index + 1).circle").font(.subheadline)
                    }
                    if let last = alerts.last {
                        LabeledContent("Last one received", value: "\(last.text), \(last.at.formatted(date: .omitted, time: .shortened))")
                            .accessibilityIdentifier("lastAlert")
                    }
                    if let url = URL(string: "shortcuts://") { Link("Open Shortcuts", destination: url) }
                } header: {
                    Text("2. WhatsApp")
                } footer: {
                    Text("iOS gives an app no access to WhatsApp, so the Shortcuts app hands each message over. This is set up once. For a WhatsApp locked with Face ID by iOS, muted chats or hidden previews, nothing or no name arrives.")
                }

                Section {
                    Toggle("Phone battery low and charging", isOn: $alerts.battery)
                    Toggle("Say alerts in the helmet", isOn: $alerts.speaks)
                } header: {
                    Text("3. Phone and helmet")
                } footer: {
                    Text("Low battery comes at 20, 10 and 5 percent. You are also told when charging starts, or stops because a cable came loose. Alerts are spoken only through earphones or a helmet, and never cut off a direction.")
                }

                Section("Calls") {
                    Text("The dash shows calls, the caller's name and missed calls by itself. In iPhone Settings, Bluetooth, tap the i beside your bike and turn on Share System Notifications. The app pauses its own messages during a call and never covers one.")
                        .font(.subheadline)
                }
            }
            .listRowBackground(RideTheme.card)
        }
        .rideListStyle()
        .navigationTitle("Alerts")
        .navigationBarTitleDisplayMode(.inline)
    }

    static let steps = [
        "In Shortcuts, open Automation and add one for notifications, with WhatsApp as the app.",
        "Choose to run it immediately, without asking.",
        "Add the action Show a message on my dash from Nightbeam.",
        "For Sender, pick the notification's Title. Fill in Message with its Body only if you want the first words too.",
    ]
}
