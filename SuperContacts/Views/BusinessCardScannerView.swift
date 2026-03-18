import SwiftUI
import VisionKit

/// Camera-based document scanner that extracts text from business cards/name tags
struct BusinessCardScannerView: View {
    @Environment(\.dismiss) private var dismiss
    
    var onScanComplete: (ScannedCardData) -> Void
    
    var body: some View {
        NavigationStack {
            if DataScannerViewController.isSupported && DataScannerViewController.isAvailable {
                DataScannerRepresentable(onScanComplete: { data in
                    onScanComplete(data)
                    dismiss()
                })
                .navigationTitle("Scan Card")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                }
                .ignoresSafeArea(.container, edges: .bottom)
            } else {
                VStack(spacing: 16) {
                    Image(systemName: "camera.viewfinder")
                        .font(.system(size: 60))
                        .foregroundStyle(.secondary)
                    Text("Camera scanning not available")
                        .font(.headline)
                    Text("This device doesn't support text scanning.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Button("Done") { dismiss() }
                        .buttonStyle(.borderedProminent)
                }
                .padding()
            }
        }
    }
}

// MARK: - Scanned Data

struct ScannedCardData {
    var firstName: String = ""
    var lastName: String = ""
    var phone: String = ""
    var email: String = ""
    var company: String = ""
    var jobTitle: String = ""
}

// MARK: - DataScanner UIKit Wrapper

struct DataScannerRepresentable: UIViewControllerRepresentable {
    var onScanComplete: (ScannedCardData) -> Void
    
    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.text()],
            qualityLevel: .balanced,
            recognizesMultipleItems: true,
            isHighFrameRateTrackingEnabled: false,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        return scanner
    }
    
    func updateUIViewController(_ uiViewController: DataScannerViewController, context: Context) {
        try? uiViewController.startScanning()
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(onScanComplete: onScanComplete)
    }
    
    class Coordinator: NSObject, DataScannerViewControllerDelegate, @unchecked Sendable {
        var onScanComplete: (ScannedCardData) -> Void
        private var capturedTexts: Set<String> = []
        private var debounceTimer: Timer?
        
        init(onScanComplete: @escaping (ScannedCardData) -> Void) {
            self.onScanComplete = onScanComplete
        }
        
        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            // Collect all text items
            for item in allItems {
                if case .text(let text) = item {
                    capturedTexts.insert(text.transcript)
                }
            }
            
            // Debounce: wait for scanning to stabilize
            debounceTimer?.invalidate()
            let texts = Array(capturedTexts)
            debounceTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: false) { [weak self] _ in
                guard let self = self else { return }
                let data = self.parseBusinessCard(texts)
                DispatchQueue.main.async {
                    dataScanner.stopScanning()
                    HapticManager.success()
                    self.onScanComplete(data)
                }
            }
        }
        
        // MARK: - Text Parsing
        
        private nonisolated func parseBusinessCard(_ lines: [String]) -> ScannedCardData {
            var data = ScannedCardData()
            
            let allText = lines.joined(separator: "\n")
            let allLines = allText.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            
            for line in allLines {
                // Email detection
                if data.email.isEmpty, let email = extractEmail(from: line) {
                    data.email = email
                    continue
                }
                
                // Phone detection
                if data.phone.isEmpty, let phone = extractPhone(from: line) {
                    data.phone = phone
                    continue
                }
            }
            
            // Name detection: first line that looks like a name (2-3 capitalized words, no special chars)
            for line in allLines {
                if data.firstName.isEmpty && looksLikeName(line) {
                    let parts = line.split(separator: " ").map(String.init)
                    if parts.count >= 2 {
                        data.firstName = parts[0]
                        data.lastName = parts.dropFirst().joined(separator: " ")
                    } else if parts.count == 1 {
                        data.firstName = parts[0]
                    }
                    break
                }
            }
            
            // Company: usually the line after the name or a line with Inc, LLC, Corp, etc.
            for line in allLines {
                let lower = line.lowercased()
                if lower != "\(data.firstName) \(data.lastName)".lowercased(),
                   !line.contains("@"), extractPhone(from: line) == nil,
                   (lower.contains("inc") || lower.contains("llc") || lower.contains("corp") ||
                    lower.contains("ltd") || lower.contains("co.") ||
                    (line.first?.isUppercase == true && !looksLikeName(line) && line.count > 3 && line.count < 40)) {
                    if data.company.isEmpty {
                        data.company = line
                    } else if data.jobTitle.isEmpty && data.company != line {
                        data.jobTitle = line
                    }
                }
            }
            
            return data
        }
        
        private nonisolated func extractEmail(from text: String) -> String? {
            let pattern = "[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}"
            if let range = text.range(of: pattern, options: .regularExpression) {
                return String(text[range])
            }
            return nil
        }
        
        private nonisolated func extractPhone(from text: String) -> String? {
            let digits = text.filter { $0.isNumber || $0 == "+" }
            if digits.count >= 7 && digits.count <= 15 {
                // Check if the original text looks phone-like
                let phoneChars = Set("0123456789+-() .")
                let ratio = Double(text.filter { phoneChars.contains($0) }.count) / Double(max(text.count, 1))
                if ratio > 0.7 {
                    return text.trimmingCharacters(in: .whitespaces)
                }
            }
            return nil
        }
        
        private nonisolated func looksLikeName(_ text: String) -> Bool {
            let words = text.split(separator: " ").map(String.init)
            guard words.count >= 2, words.count <= 4 else { return false }
            // Most words should start with uppercase letter
            let capitalizedCount = words.filter { $0.first?.isUppercase == true }.count
            guard capitalizedCount >= words.count - 1 else { return false }
            // No special characters typical of non-names
            let hasSpecial = text.contains("@") || text.contains(".com") || text.contains("(") || text.contains("#")
            return !hasSpecial
        }
    }
}
