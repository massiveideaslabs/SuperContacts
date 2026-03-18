import SwiftUI
import SwiftData
import MapKit

struct MeetingDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    let meeting: MeetingContact
    
    @State private var isEditing = false
    @State private var editDate: Date = Date()
    @State private var editLocationName: String = ""
    @State private var editLocationDetails: String = ""
    @State private var editNotes: String = ""
    @State private var showDeleteAlert = false
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Header / Avatar
                headerSection
                
                // Meeting Info Cards
                infoCards
                
                // Mini Map
                if meeting.coordinate != nil {
                    miniMapSection
                }
                
                // Notes
                if let notes = meeting.notes, !notes.isEmpty {
                    notesSection(notes)
                }
                
                // Actions
                actionButtons
            }
            .padding()
        }
        .navigationTitle("Meeting Details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(isEditing ? "Done" : "Edit") {
                    if isEditing {
                        saveEdits()
                    } else {
                        startEditing()
                    }
                    isEditing.toggle()
                }
            }
        }
        .alert("Delete Meeting?", isPresented: $showDeleteAlert) {
            Button("Delete", role: .destructive) {
                modelContext.delete(meeting)
                dismiss()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This will permanently remove this meeting record.")
        }
    }
    
    private var headerSection: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(avatarGradient)
                    .frame(width: 80, height: 80)
                
                Text(meeting.initials)
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(.white)
            }
            .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
            
            Text(meeting.fullName)
                .font(.title.bold())
        }
        .padding(.top, 8)
    }
    
    private var infoCards: some View {
        VStack(spacing: 12) {
            // Date card
            if isEditing {
                HStack {
                    Image(systemName: "calendar")
                        .font(.title3)
                        .foregroundStyle(.blue)
                        .frame(width: 32)
                    DatePicker("Date", selection: $editDate, displayedComponents: .date)
                }
                .padding()
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
            } else {
                infoCard(
                    icon: "calendar",
                    iconColor: .blue,
                    title: "Date Met",
                    value: meeting.meetingDate.formatted(date: .long, time: .omitted)
                )
            }
            
            // Location card
            if isEditing {
                HStack {
                    Image(systemName: "mappin.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.orange)
                        .frame(width: 32)
                    TextField("Location name", text: $editLocationName)
                }
                .padding()
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
            } else if let locationName = meeting.meetingLocationName {
                infoCard(
                    icon: "mappin.circle.fill",
                    iconColor: .orange,
                    title: "Location",
                    value: locationName
                )
            }
            
            // Location details
            if isEditing {
                HStack(alignment: .top) {
                    Image(systemName: "text.bubble")
                        .font(.title3)
                        .foregroundStyle(.purple)
                        .frame(width: 32)
                    TextField("Event or occasion...", text: $editLocationDetails, axis: .vertical)
                        .lineLimit(2...4)
                }
                .padding()
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
            } else if let details = meeting.locationDetails, !details.isEmpty {
                infoCard(
                    icon: "text.bubble",
                    iconColor: .purple,
                    title: "Location Details",
                    value: details
                )
            }
            
            // Notes (editable)
            if isEditing {
                HStack(alignment: .top) {
                    Image(systemName: "note.text")
                        .font(.title3)
                        .foregroundStyle(.indigo)
                        .frame(width: 32)
                    TextField("Notes...", text: $editNotes, axis: .vertical)
                        .lineLimit(3...6)
                }
                .padding()
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
            }
            
            // Time since
            infoCard(
                icon: "clock",
                iconColor: .green,
                title: "Time Since",
                value: timeSince(meeting.meetingDate)
            )
        }
    }
    
    private func infoCard(icon: String, iconColor: Color, title: String, value: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(iconColor)
                .frame(width: 32)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.body.weight(.medium))
            }
            
            Spacer()
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }
    
    @ViewBuilder
    private var miniMapSection: some View {
        if let coord = meeting.coordinate {
            VStack(alignment: .leading, spacing: 8) {
                Text("Meeting Location")
                    .font(.headline)
                
                Map(initialPosition: .region(MKCoordinateRegion(
                    center: coord,
                    latitudinalMeters: 1000,
                    longitudinalMeters: 1000
                ))) {
                    Marker(meeting.fullName, coordinate: coord)
                        .tint(.orange)
                }
                .frame(height: 200)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .allowsHitTesting(false)
                
                Button {
                    let mapItem = MKMapItem(placemark: MKPlacemark(coordinate: coord))
                    mapItem.name = meeting.meetingLocationName ?? meeting.fullName
                    mapItem.openInMaps()
                } label: {
                    Label("Open in Apple Maps", systemImage: "arrow.up.right.square")
                        .font(.subheadline)
                }
            }
        }
    }
    
    private func notesSection(_ notes: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Notes")
                .font(.headline)
            
            Text(notes)
                .font(.body)
                .foregroundStyle(.secondary)
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
        }
    }
    
    private var actionButtons: some View {
        Button(role: .destructive) {
            showDeleteAlert = true
        } label: {
            Label("Delete Meeting", systemImage: "trash")
                .font(.body)
                .frame(maxWidth: .infinity)
                .padding()
        }
        .buttonStyle(.bordered)
        .tint(.red)
        .padding(.top, 8)
    }
    
    private var avatarGradient: LinearGradient {
        let hash = abs(meeting.fullName.hashValue)
        let hue = Double(hash % 360) / 360.0
        return LinearGradient(
            colors: [
                Color(hue: hue, saturation: 0.6, brightness: 0.85),
                Color(hue: (hue + 0.1).truncatingRemainder(dividingBy: 1.0), saturation: 0.7, brightness: 0.7)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
    
    private func timeSince(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: Date())
    }
    
    private func startEditing() {
        editDate = meeting.meetingDate
        editLocationName = meeting.meetingLocationName ?? ""
        editLocationDetails = meeting.locationDetails ?? ""
        editNotes = meeting.notes ?? ""
    }
    
    private func saveEdits() {
        meeting.meetingDate = editDate
        meeting.meetingLocationName = editLocationName.isEmpty ? nil : editLocationName
        meeting.locationDetails = editLocationDetails.isEmpty ? nil : editLocationDetails
        meeting.notes = editNotes.isEmpty ? nil : editNotes
    }
}

#Preview {
    NavigationStack {
        MeetingDetailView(meeting: MeetingContact(
            contactIdentifier: "preview",
            firstName: "John",
            lastName: "Doe",
            meetingDate: Date().addingTimeInterval(-86400 * 30),
            meetingLatitude: 40.7128,
            meetingLongitude: -74.0060,
            meetingLocationName: "Blue Bottle Coffee, NYC",
            notes: "Met at a tech meetup. Really interesting conversation about SwiftUI."
        ))
    }
    .modelContainer(for: MeetingContact.self, inMemory: true)
}
