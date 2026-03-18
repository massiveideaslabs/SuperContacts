import Foundation
import Contacts

struct LabeledValue: Hashable {
    let label: String
    let value: String
}

struct SimpleContact: Identifiable, Hashable {
    let id: String // CNContact.identifier
    let firstName: String
    let lastName: String
    let phoneNumbers: [LabeledValue]
    let emails: [LabeledValue]
    let company: String?
    let jobTitle: String?
    let birthday: DateComponents?
    let urlString: String?
    let thumbnailData: Data?
    
    // Backward-compatible accessors
    var phoneNumber: String? { phoneNumbers.first?.value }
    var email: String? { emails.first?.value }
    
    var fullName: String {
        let name = "\(firstName) \(lastName)".trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? "Unknown" : name
    }
    
    var initials: String {
        let first = firstName.first.map(String.init) ?? ""
        let last = lastName.first.map(String.init) ?? ""
        let result = "\(first)\(last)"
        return result.isEmpty ? "?" : result
    }
}

// Helper to convert CNLabeledValue labels to readable strings
private func readableLabel(_ label: String?) -> String {
    guard let label = label else { return "Other" }
    switch label {
    case CNLabelPhoneNumberMobile: return "Mobile"
    case CNLabelPhoneNumberiPhone: return "iPhone"
    case CNLabelPhoneNumberMain: return "Main"
    case CNLabelHome: return "Home"
    case CNLabelWork: return "Work"
    case CNLabelOther: return "Other"
    default:
        // Strip the "_$!<" and ">!$_" wrappers
        return label.replacingOccurrences(of: "_$!<", with: "")
                     .replacingOccurrences(of: ">!$_", with: "")
    }
}

@MainActor
class ContactsService: ObservableObject {
    @Published var contacts: [SimpleContact] = []
    @Published var authorizationStatus: CNAuthorizationStatus = .notDetermined
    @Published var errorMessage: String?
    
    private let store = CNContactStore()
    
    init() {
        authorizationStatus = CNContactStore.authorizationStatus(for: .contacts)
    }
    
    func requestAccess() async {
        do {
            let granted = try await store.requestAccess(for: .contacts)
            authorizationStatus = CNContactStore.authorizationStatus(for: .contacts)
            if granted {
                await fetchContacts()
            }
        } catch {
            errorMessage = "Failed to request contacts access: \(error.localizedDescription)"
        }
    }
    
    func fetchContacts() async {
        let keysToFetch: [CNKeyDescriptor] = [
            CNContactIdentifierKey as CNKeyDescriptor,
            CNContactGivenNameKey as CNKeyDescriptor,
            CNContactFamilyNameKey as CNKeyDescriptor,
            CNContactPhoneNumbersKey as CNKeyDescriptor,
            CNContactEmailAddressesKey as CNKeyDescriptor,
            CNContactOrganizationNameKey as CNKeyDescriptor,
            CNContactJobTitleKey as CNKeyDescriptor,
            CNContactBirthdayKey as CNKeyDescriptor,
            CNContactUrlAddressesKey as CNKeyDescriptor,
            CNContactThumbnailImageDataKey as CNKeyDescriptor
        ]
        
        let request = CNContactFetchRequest(keysToFetch: keysToFetch)
        request.sortOrder = .givenName
        
        let contactStore = self.store
        let result: Result<[SimpleContact], Error> = await Task.detached {
            var fetched: [SimpleContact] = []
            do {
                try contactStore.enumerateContacts(with: request) { contact, _ in
                    let phones = contact.phoneNumbers.map { labeled in
                        LabeledValue(
                            label: readableLabel(labeled.label),
                            value: labeled.value.stringValue
                        )
                    }
                    let emails = contact.emailAddresses.map { labeled in
                        LabeledValue(
                            label: readableLabel(labeled.label),
                            value: labeled.value as String
                        )
                    }
                    
                    let simple = SimpleContact(
                        id: contact.identifier,
                        firstName: contact.givenName,
                        lastName: contact.familyName,
                        phoneNumbers: phones,
                        emails: emails,
                        company: contact.organizationName.isEmpty ? nil : contact.organizationName,
                        jobTitle: contact.jobTitle.isEmpty ? nil : contact.jobTitle,
                        birthday: contact.birthday,
                        urlString: contact.urlAddresses.first?.value as String?,
                        thumbnailData: contact.thumbnailImageData
                    )
                    fetched.append(simple)
                }
                return .success(fetched)
            } catch {
                return .failure(error)
            }
        }.value
        
        switch result {
        case .success(let fetched):
            contacts = fetched
        case .failure(let error):
            errorMessage = "Failed to fetch contacts: \(error.localizedDescription)"
        }
    }
    
    /// Creates a new contact in the system Contacts and returns its identifier
    func saveNewContact(
        firstName: String,
        lastName: String,
        phones: [(label: String, value: String)]?,
        emails: [(label: String, value: String)]?,
        company: String?,
        jobTitle: String?,
        url: String?,
        birthday: DateComponents?,
        photoData: Data?
    ) async -> String? {
        let newContact = CNMutableContact()
        newContact.givenName = firstName
        newContact.familyName = lastName
        
        if let phones = phones {
            newContact.phoneNumbers = phones.map { entry in
                let cnLabel: String
                switch entry.label {
                case "Mobile": cnLabel = CNLabelPhoneNumberMobile
                case "Home": cnLabel = CNLabelHome
                case "Work": cnLabel = CNLabelWork
                case "Main": cnLabel = CNLabelPhoneNumberMain
                default: cnLabel = CNLabelOther
                }
                return CNLabeledValue(label: cnLabel, value: CNPhoneNumber(stringValue: entry.value))
            }
        }
        
        if let emails = emails {
            newContact.emailAddresses = emails.map { entry in
                let cnLabel: String
                switch entry.label {
                case "Home": cnLabel = CNLabelHome
                case "Work": cnLabel = CNLabelWork
                default: cnLabel = CNLabelOther
                }
                return CNLabeledValue(label: cnLabel, value: entry.value as NSString)
            }
        }
        
        if let company = company, !company.isEmpty {
            newContact.organizationName = company
        }
        
        if let jobTitle = jobTitle, !jobTitle.isEmpty {
            newContact.jobTitle = jobTitle
        }
        
        if let url = url, !url.isEmpty {
            newContact.urlAddresses = [CNLabeledValue(label: CNLabelURLAddressHomePage, value: url as NSString)]
        }
        
        if let birthday = birthday {
            newContact.birthday = birthday
        }
        
        if let photoData = photoData {
            newContact.imageData = photoData
        }
        
        let saveRequest = CNSaveRequest()
        saveRequest.add(newContact, toContainerWithIdentifier: nil)
        
        do {
            try store.execute(saveRequest)
            await fetchContacts()
            return newContact.identifier
        } catch {
            errorMessage = "Failed to save contact: \(error.localizedDescription)"
            return nil
        }
    }
    
    func searchContacts(query: String) -> [SimpleContact] {
        guard !query.isEmpty else { return contacts }
        let lowered = query.lowercased()
        return contacts.filter {
            $0.firstName.lowercased().contains(lowered) ||
            $0.lastName.lowercased().contains(lowered) ||
            $0.fullName.lowercased().contains(lowered) ||
            ($0.company?.lowercased().contains(lowered) ?? false)
        }
    }
    
    /// Updates an existing system contact
    func updateContact(
        identifier: String,
        firstName: String,
        lastName: String,
        phones: [(label: String, value: String)]?,
        emails: [(label: String, value: String)]?,
        company: String?,
        jobTitle: String?,
        url: String?,
        birthday: DateComponents?,
        photoData: Data?
    ) async -> Bool {
        let keysToFetch: [CNKeyDescriptor] = [
            CNContactGivenNameKey as CNKeyDescriptor,
            CNContactFamilyNameKey as CNKeyDescriptor,
            CNContactPhoneNumbersKey as CNKeyDescriptor,
            CNContactEmailAddressesKey as CNKeyDescriptor,
            CNContactOrganizationNameKey as CNKeyDescriptor,
            CNContactJobTitleKey as CNKeyDescriptor,
            CNContactBirthdayKey as CNKeyDescriptor,
            CNContactUrlAddressesKey as CNKeyDescriptor,
            CNContactImageDataKey as CNKeyDescriptor
        ]
        
        guard let cnContact = try? store.unifiedContact(withIdentifier: identifier, keysToFetch: keysToFetch) else {
            errorMessage = "Could not find contact to update"
            return false
        }
        
        let mutable = cnContact.mutableCopy() as! CNMutableContact
        mutable.givenName = firstName
        mutable.familyName = lastName
        
        if let phones = phones {
            mutable.phoneNumbers = phones.map { entry in
                let cnLabel: String
                switch entry.label {
                case "Mobile": cnLabel = CNLabelPhoneNumberMobile
                case "Home": cnLabel = CNLabelHome
                case "Work": cnLabel = CNLabelWork
                case "Main": cnLabel = CNLabelPhoneNumberMain
                default: cnLabel = CNLabelOther
                }
                return CNLabeledValue(label: cnLabel, value: CNPhoneNumber(stringValue: entry.value))
            }
        }
        
        if let emails = emails {
            mutable.emailAddresses = emails.map { entry in
                let cnLabel: String
                switch entry.label {
                case "Home": cnLabel = CNLabelHome
                case "Work": cnLabel = CNLabelWork
                default: cnLabel = CNLabelOther
                }
                return CNLabeledValue(label: cnLabel, value: entry.value as NSString)
            }
        }
        
        mutable.organizationName = company ?? ""
        mutable.jobTitle = jobTitle ?? ""
        
        if let url = url, !url.isEmpty {
            mutable.urlAddresses = [CNLabeledValue(label: CNLabelURLAddressHomePage, value: url as NSString)]
        } else {
            mutable.urlAddresses = []
        }
        
        mutable.birthday = birthday
        
        if let photoData = photoData {
            mutable.imageData = photoData
        }
        
        let saveRequest = CNSaveRequest()
        saveRequest.update(mutable)
        
        do {
            try store.execute(saveRequest)
            await fetchContacts()
            return true
        } catch {
            errorMessage = "Failed to update contact: \(error.localizedDescription)"
            return false
        }
    }
}
