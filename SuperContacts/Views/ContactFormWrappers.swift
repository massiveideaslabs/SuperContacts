import SwiftUI
import ContactsUI

/// Wraps CNContactViewController for creating a new contact with full Apple Contacts UI
struct NewContactFormView: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss
    var onContactCreated: (String, String, String) -> Void  // (identifier, firstName, lastName)
    
    func makeUIViewController(context: Context) -> UINavigationController {
        let newContact = CNMutableContact()
        let vc = CNContactViewController(forNewContact: newContact)
        vc.delegate = context.coordinator
        
        let nav = UINavigationController(rootViewController: vc)
        return nav
    }
    
    func updateUIViewController(_ uiViewController: UINavigationController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, CNContactViewControllerDelegate {
        let parent: NewContactFormView
        
        init(_ parent: NewContactFormView) {
            self.parent = parent
        }
        
        func contactViewController(_ viewController: CNContactViewController, didCompleteWith contact: CNContact?) {
            if let contact = contact {
                parent.onContactCreated(contact.identifier, contact.givenName, contact.familyName)
            }
            parent.dismiss()
        }
    }
}

/// Wraps CNContactViewController for viewing/editing an existing contact with full Apple Contacts UI
struct ExistingContactFormView: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss
    let contactIdentifier: String
    
    func makeUIViewController(context: Context) -> UINavigationController {
        let store = CNContactStore()
        let keysToFetch: [CNKeyDescriptor] = [
            CNContactViewController.descriptorForRequiredKeys()
        ]
        
        do {
            let contact = try store.unifiedContact(withIdentifier: contactIdentifier, keysToFetch: keysToFetch)
            let vc = CNContactViewController(for: contact)
            vc.delegate = context.coordinator
            vc.allowsEditing = true
            vc.allowsActions = true
            
            let nav = UINavigationController(rootViewController: vc)
            return nav
        } catch {
            // If we can't load the contact, show an empty nav controller
            let nav = UINavigationController()
            return nav
        }
    }
    
    func updateUIViewController(_ uiViewController: UINavigationController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, CNContactViewControllerDelegate {
        let parent: ExistingContactFormView
        
        init(_ parent: ExistingContactFormView) {
            self.parent = parent
        }
        
        func contactViewController(_ viewController: CNContactViewController, didCompleteWith contact: CNContact?) {
            parent.dismiss()
        }
    }
}
