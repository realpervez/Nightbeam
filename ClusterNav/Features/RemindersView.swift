import SwiftUI

struct RemindersView: View {
    @Environment(AppModel.self) private var model
    @State private var service = ""

    var body: some View {
        List {
            Group {
                if let problem = model.reminders.problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle").foregroundStyle(.orange) }
                }
                if !model.reminders.notificationsAllowed {
                    Section { Label("Notifications are off for N160 Cluster in iPhone Settings, so you won't be reminded.", systemImage: "bell.slash").foregroundStyle(.orange) }
                }
                Section {
                    ForEach(BikeDue.allCases) { item in
                        Toggle(item.title, isOn: Binding(get: { model.reminders.due.dates[item] != nil },
                                                         set: { model.reminders.set($0 ? Calendar.current.date(byAdding: .month, value: 1, to: Date()) : nil, for: item) }))
                            .accessibilityIdentifier("reminder-\(item.rawValue)")
                        if let date = model.reminders.due.dates[item] {
                            DatePicker("Date", selection: Binding(get: { date }, set: { model.reminders.set($0, for: item) }), displayedComponents: .date)
                        }
                    }
                } footer: {
                    Text("You are reminded 15 days before, 3 days before and on the day, at 9 in the morning. The insurance policy, the PUC certificate and the licence have their dates printed on them.")
                }
                Section {
                    LabeledContent("Service due at, km") {
                        TextField("0", text: $service).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                            .onChange(of: service) { _, text in model.reminders.setServiceOdometer(FuelView.value(text).flatMap { $0 > 0 ? $0 : nil }) }
                    }
                } footer: {
                    Text("Shown with your fuel log, to compare with the odometer.")
                }
            }
            .listRowBackground(RideTheme.card)
        }
        .rideListStyle()
        .navigationTitle("Expiry and service")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { service = model.reminders.due.serviceOdometer.map { String(Int($0)) } ?? "" }
    }
}
