import SwiftUI
import CoreImage.CIFilterBuiltins
import Contacts

struct QRCodeView: View {
    @EnvironmentObject private var contactsService: ContactsService
    @EnvironmentObject private var locationService: LocationService
    @AppStorage("myContactIdentifier") private var myContactIdentifier: String = ""
    
    @State private var showContactPicker = false
    @State private var myContact: SimpleContact?
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 28) {
                    if let contact = myContact {
                        // Header
                        VStack(spacing: 8) {
                            if let photoData = contact.thumbnailData,
                               let uiImage = UIImage(data: photoData) {
                                Image(uiImage: uiImage)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 72, height: 72)
                                    .clipShape(Circle())
                            } else {
                                ZStack {
                                    Circle()
                                        .fill(.blue.gradient)
                                        .frame(width: 72, height: 72)
                                    Text(contact.initials)
                                        .font(.system(size: 28, weight: .bold))
                                        .foregroundStyle(.white)
                                }
                            }
                            
                            Text(contact.fullName)
                                .font(.title2.bold())
                            
                            if let company = contact.company {
                                Text(company)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        
                        // QR Code
                        let vCard = generateVCard(for: contact)
                        if let qrImage = generateQRCode(from: vCard) {
                            Image(uiImage: qrImage)
                                .interpolation(.none)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 240, height: 240)
                                .padding(20)
                                .background(
                                    RoundedRectangle(cornerRadius: 20)
                                        .fill(.white)
                                        .shadow(color: .black.opacity(0.1), radius: 12, y: 4)
                                )
                        }
                        
                        Text("Scan to add me as a contact")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        
                        // Change card button
                        Button {
                            showContactPicker = true
                        } label: {
                            Label("Change My Card", systemImage: "person.crop.circle")
                                .font(.subheadline)
                        }
                        .padding(.top, 4)
                        
                    } else {
                        // Setup prompt
                        VStack(spacing: 20) {
                            Image(systemName: "qrcode")
                                .font(.system(size: 72))
                                .foregroundStyle(.secondary)
                            
                            Text("Share Your Contact")
                                .font(.title2.bold())
                            
                            Text("Select your contact card to generate a QR code that others can scan to instantly add you.")
                                .font(.body)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal)
                            
                            Button {
                                showContactPicker = true
                            } label: {
                                Label("Select My Card", systemImage: "person.crop.circle.badge.plus")
                                    .font(.headline)
                                    .padding(.horizontal, 24)
                                    .padding(.vertical, 12)
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        .padding(.top, 60)
                    }
                }
                .padding()
            }
            .navigationTitle("My QR Code")
            .sheet(isPresented: $showContactPicker) {
                ContactPickerSheet(contacts: contactsService.contacts) { selected in
                    myContactIdentifier = selected.id
                    myContact = selected
                }
            }
            .onAppear {
                loadMyContact()
                // Trigger location detection for the smart note
                if locationService.authorizationStatus == .authorizedWhenInUse || locationService.authorizationStatus == .authorizedAlways {
                    locationService.getCurrentLocation()
                }
            }
        }
    }
    
    // MARK: - Load saved contact
    
    private func loadMyContact() {
        guard !myContactIdentifier.isEmpty else { return }
        myContact = contactsService.contacts.first { $0.id == myContactIdentifier }
    }
    
    // MARK: - vCard Generation
    
    private func generateVCard(for contact: SimpleContact) -> String {
        var vCard = "BEGIN:VCARD\nVERSION:3.0\n"
        vCard += "N:\(contact.lastName);\(contact.firstName);;;\n"
        vCard += "FN:\(contact.fullName)\n"
        
        // All phone numbers
        for phone in contact.phoneNumbers {
            let typeMap = ["Mobile": "CELL", "Home": "HOME", "Work": "WORK", "Main": "MAIN", "iPhone": "IPHONE"]
            let type = typeMap[phone.label] ?? "VOICE"
            vCard += "TEL;TYPE=\(type):\(phone.value)\n"
        }
        
        // All emails
        for email in contact.emails {
            let typeMap = ["Home": "HOME", "Work": "WORK"]
            let type = typeMap[email.label] ?? "INTERNET"
            vCard += "EMAIL;TYPE=\(type):\(email.value)\n"
        }
        
        if let company = contact.company {
            vCard += "ORG:\(company)\n"
        }
        
        if let jobTitle = contact.jobTitle {
            vCard += "TITLE:\(jobTitle)\n"
        }
        
        if let url = contact.urlString {
            vCard += "URL:\(url)\n"
        }
        
        // Smart NOTE: date, location, and promo
        let dateStr = Date().formatted(date: .long, time: .omitted)
        var noteParts: [String] = ["Met on \(dateStr)"]
        
        if let venue = locationService.nearbyPlaceName ?? locationService.currentPlaceName {
            noteParts[0] += " at \(venue)"
        }
        
        noteParts.append("")
        noteParts.append("\u{1F4F1} Download Contact Clue to track when & where you meet people!")
        noteParts.append("https://apps.apple.com/app/supercontacts")
        
        // vCard NOTE uses escaped newlines
        let noteValue = noteParts.joined(separator: "\\n")
        vCard += "NOTE:\(noteValue)\n"
        
        vCard += "END:VCARD"
        return vCard
    }
    
    // MARK: - QR Code Generation
    
    private func generateQRCode(from string: String) -> UIImage? {
        let context = CIContext()
        let filter = CIFilter.qrCodeGenerator()
        
        guard let data = string.data(using: .utf8) else { return nil }
        filter.setValue(data, forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        
        guard let outputImage = filter.outputImage else { return nil }
        
        // Scale up the QR code for crisp rendering
        let scale = 720.0 / outputImage.extent.width
        let scaledImage = outputImage.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        
        guard let cgImage = context.createCGImage(scaledImage, from: scaledImage.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

// MARK: - Contact Picker Sheet

struct ContactPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let contacts: [SimpleContact]
    let onSelect: (SimpleContact) -> Void
    
    @State private var searchText = ""
    
    private var filteredContacts: [SimpleContact] {
        if searchText.isEmpty { return contacts }
        let lowered = searchText.lowercased()
        return contacts.filter { $0.fullName.lowercased().contains(lowered) }
    }
    
    var body: some View {
        NavigationStack {
            List(filteredContacts) { contact in
                Button {
                    onSelect(contact)
                    dismiss()
                } label: {
                    HStack(spacing: 12) {
                        if let photoData = contact.thumbnailData,
                           let uiImage = UIImage(data: photoData) {
                            Image(uiImage: uiImage)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 36, height: 36)
                                .clipShape(Circle())
                        } else {
                            ZStack {
                                Circle()
                                    .fill(.gray.opacity(0.3))
                                    .frame(width: 36, height: 36)
                                Text(contact.initials)
                                    .font(.system(size: 14, weight: .semibold))
                            }
                        }
                        
                        VStack(alignment: .leading) {
                            Text(contact.fullName)
                                .font(.body)
                                .foregroundStyle(.primary)
                            if let company = contact.company {
                                Text(company)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .searchable(text: $searchText, prompt: "Search contacts")
            .navigationTitle("Select Your Card")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

#Preview {
    QRCodeView()
        .environmentObject(ContactsService())
}
