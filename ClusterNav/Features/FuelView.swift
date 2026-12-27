import RideCore
import SwiftUI

struct FuelView: View {
    @Environment(AppModel.self) private var model
    @State private var adding = false

    private var log: FuelLog { model.fuel.log }

    var body: some View {
        let stretches = Dictionary(uniqueKeysWithValues: log.stretches.map { ($0.fill, $0) })
        List {
            Group {
                if let problem = model.fuel.problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle").foregroundStyle(.orange) }
                }
                Section {
                    LabeledContent("Average mileage", value: log.kilometresPerLitre.map { Self.number($0) + " km/l" } ?? "After two full tanks")
                        .accessibilityIdentifier("averageMileage")
                    if let cost = log.costPerKilometre { LabeledContent("Petrol per km", value: "₹" + Self.number(cost, 2)) }
                    if let by = log.fillUpBy { LabeledContent("Fill up by about", value: Self.number(by, 0) + " km") }
                    if let service = model.reminders.due.serviceOdometer { LabeledContent("Next service at", value: Self.number(service, 0) + " km") }
                } footer: {
                    Text("Mileage is measured from one full tank to the next. Small fills in between are counted, so add those too. Fill up by leaves 2.5 of the 14 litres in the tank and is only an estimate; trust the bike's fuel gauge.")
                }
                Section("Fills") {
                    if log.fills.isEmpty { Text("No fills yet. Add one at your next stop for petrol.").foregroundStyle(.secondary) }
                    ForEach(log.fills.reversed()) { fill in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("\(Self.number(fill.odometer, 0)) km").font(.headline)
                                Spacer()
                                Text("₹" + Self.number(fill.cost, 0)).font(.headline)
                            }
                            Text("\(fill.date.formatted(date: .abbreviated, time: .omitted)) · \(Self.number(fill.litres, 2)) l at ₹\(Self.number(fill.pricePerLitre, 2))\(fill.full ? " · full tank" : "")")
                                .font(.caption).foregroundStyle(.secondary)
                            if let stretch = stretches[fill.id] {
                                Text("\(Self.number(stretch.kilometresPerLitre)) km/l over \(Self.number(stretch.kilometres, 0)) km")
                                    .font(.subheadline.weight(.semibold)).foregroundStyle(RideTheme.accent)
                            }
                        }
                        .accessibilityElement(children: .combine)
                        .swipeActions { Button("Delete", role: .destructive) { model.fuel.remove(fill.id) } }
                    }
                }
            }
            .listRowBackground(RideTheme.card)
        }
        .rideListStyle()
        .navigationTitle("Fuel and mileage")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Add a fill", systemImage: "plus") { adding = true }.accessibilityIdentifier("addFill")
            }
        }
        .sheet(isPresented: $adding) { AddFillView() }
    }

    static func number(_ value: Double, _ places: Int = 1) -> String { value.formatted(.number.precision(.fractionLength(0...places))) }

    /// What was typed, with this phone's decimal sign and any thousands separators.
    static func value(_ text: String, locale: Locale = .current) -> Double? {
        let decimal = locale.decimalSeparator ?? "."
        let plain = text.filter { $0.isNumber || String($0) == decimal }.replacingOccurrences(of: decimal, with: ".")
        return Double(plain)
    }
}

private struct AddFillView: View {
    enum Amount: String, CaseIterable { case litres = "Litres", rupees = "Rupees" }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date()
    @State private var odometer = ""
    @State private var price = ""
    @State private var amount = ""
    @State private var unit = Amount.litres
    @State private var full = true
    @State private var problem: String?

    private var litres: Double {
        let typed = FuelView.value(amount) ?? 0
        guard unit == .rupees else { return typed }
        guard let price = FuelView.value(price), price > 0 else { return 0 }
        return typed / price
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    field("Odometer, km", text: $odometer, id: "fillOdometer")
                    field("Price of one litre, ₹", text: $price, id: "fillPrice")
                    Picker("Amount in", selection: $unit) { ForEach(Amount.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
                        .pickerStyle(.segmented)
                    field(unit == .litres ? "Litres filled" : "Rupees paid", text: $amount, id: "fillAmount")
                    if unit == .rupees, litres > 0 { LabeledContent("Litres", value: FuelView.number(litres, 2)) }
                    Toggle("Filled to the top", isOn: $full)
                    DatePicker("Date", selection: $date, in: ...Date())
                } footer: {
                    Text("Mileage needs full tanks. Fill to the same level each time, such as the first click of the nozzle.")
                }
                if let problem { Label(problem, systemImage: "exclamationmark.triangle").foregroundStyle(.orange).accessibilityIdentifier("fillProblem") }
            }
            .navigationTitle("Add a fill")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).accessibilityIdentifier("saveFill") }
            }
            .onAppear {
                if price.isEmpty, let last = model.fuel.log.fills.last {
                    price = last.pricePerLitre.formatted(.number.grouping(.never).precision(.fractionLength(0...2)))
                }
            }
        }
    }

    private func field(_ title: String, text: Binding<String>, id: String) -> some View {
        LabeledContent(title) { TextField("0", text: text).keyboardType(.decimalPad).multilineTextAlignment(.trailing).accessibilityIdentifier(id) }
    }

    private func save() {
        problem = model.fuel.add(FuelFill(date: date, odometer: FuelView.value(odometer) ?? 0, litres: litres,
                                          pricePerLitre: FuelView.value(price) ?? 0, full: full))
        if problem == nil { dismiss() }
    }
}
