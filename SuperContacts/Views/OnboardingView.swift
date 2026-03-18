import SwiftUI

struct OnboardingView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var currentPage = 0
    
    private let totalPages = 7
    
    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $currentPage) {
                welcomePage.tag(0)
                trackMeetingsPage.tag(1)
                favoritesTagsPage.tag(2)
                groupsPage.tag(3)
                remindersPage.tag(4)
                swipeActionsPage.tag(5)
                qrCodePage.tag(6)
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            
            bottomSection
                .padding(.horizontal, 32)
                .padding(.bottom, 48)
        }
        .background(Color.surfaceBackground)
    }
    
    // MARK: - Pages
    
    private var welcomePage: some View {
        VStack(spacing: 24) {
            Spacer()
            
            ZStack {
                Circle()
                    .fill(.blue.opacity(0.15))
                    .frame(width: 140, height: 140)
                Image(systemName: "person.2.circle.fill")
                    .font(.system(size: 60))
                    .foregroundStyle(.blue)
                    .symbolRenderingMode(.hierarchical)
            }
            
            VStack(spacing: 12) {
                Text("Remember Every\nConnection")
                    .font(.system(size: 28, weight: .bold))
                    .multilineTextAlignment(.center)
                
                Text("Contact Clue goes beyond a regular contact book. Track when and where you met people, organize relationships, and never let a connection go cold.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            
            // Privacy note
            HStack(spacing: 8) {
                Image(systemName: "lock.shield.fill")
                    .foregroundStyle(.green)
                Text("Your data stays on your device. We never collect, store, or share your information.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 32)
            .padding(.top, 8)
            
            Spacer()
            Spacer()
        }
    }
    
    private var trackMeetingsPage: some View {
        featurePage(
            icon: "mappin.and.ellipse",
            color: .orange,
            title: "Track When & Where",
            subtitle: "Every contact saves the date and auto-detects the venue using your location. See all your meetings on an interactive map.",
            features: [
                ("calendar", "Date saved automatically"),
                ("location.fill", "Venue auto-detected"),
                ("map.fill", "Meetings plotted on a map")
            ]
        )
    }
    
    private var favoritesTagsPage: some View {
        featurePage(
            icon: "star.circle.fill",
            color: .yellow,
            title: "Favorites & Tags",
            subtitle: "Star your VIP contacts and add custom tags to categorize everyone. Filter your list in one tap.",
            features: [
                ("star.fill", "Star important contacts"),
                ("tag.fill", "Create custom tags (\"SXSW\", \"Investor\")"),
                ("line.3.horizontal.decrease.circle.fill", "Filter by tags or favorites")
            ]
        )
    }
    
    private var groupsPage: some View {
        featurePage(
            icon: "folder.fill",
            color: .indigo,
            title: "Organize with Groups",
            subtitle: "Create curated lists like \"Series A Investors\" or \"Austin Friends\". Groups work alongside tags for powerful organization.",
            features: [
                ("folder.badge.plus", "Create named groups"),
                ("person.3.fill", "Add contacts to multiple groups"),
                ("paintpalette.fill", "Color-coded for quick scanning")
            ]
        )
    }
    
    private var remindersPage: some View {
        featurePage(
            icon: "bell.badge.fill",
            color: .red,
            title: "Follow-Up Reminders",
            subtitle: "Set a reminder to reconnect in 1, 3, 7, or 30 days. Get a notification on your phone so no connection goes cold.",
            features: [
                ("bell.fill", "Push notifications to your phone"),
                ("clock.fill", "Quick-set 1 / 3 / 7 / 30 day intervals"),
                ("checkmark.circle.fill", "Mark as followed up when done")
            ]
        )
    }
    
    private var swipeActionsPage: some View {
        featurePage(
            icon: "hand.draw.fill",
            color: .green,
            title: "Quick Swipe Actions",
            subtitle: "Manage contacts without even opening them. Swipe for instant actions right from the list.",
            features: [
                ("star.fill", "Swipe right → Favorite"),
                ("bell.fill", "Swipe left → Set reminder"),
                ("trash.fill", "Swipe left → Delete meeting")
            ]
        )
    }
    
    private var qrCodePage: some View {
        VStack(spacing: 24) {
            Spacer()
            
            ZStack {
                Circle()
                    .fill(.purple.opacity(0.15))
                    .frame(width: 140, height: 140)
                Image(systemName: "qrcode.viewfinder")
                    .font(.system(size: 60))
                    .foregroundStyle(.purple)
                    .symbolRenderingMode(.hierarchical)
            }
            
            VStack(spacing: 12) {
                Text("Share with a Scan")
                    .font(.system(size: 28, weight: .bold))
                    .multilineTextAlignment(.center)
                
                Text("Generate a QR code for your contact card. When someone scans it, they get your info plus the date and location — automatically embedded in their notes.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            
            // Mini feature list
            VStack(alignment: .leading, spacing: 10) {
                featureRow(icon: "qrcode", color: .purple, text: "Your personal QR code")
                featureRow(icon: "note.text", color: .purple, text: "Date & location baked into their notes")
            }
            .padding(.horizontal, 40)
            .padding(.top, 4)
            
            Spacer()
            Spacer()
        }
    }
    
    // MARK: - Helpers
    
    private func featurePage(icon: String, color: Color, title: String, subtitle: String, features: [(icon: String, text: String)]) -> some View {
        VStack(spacing: 24) {
            Spacer()
            
            ZStack {
                Circle()
                    .fill(color.opacity(0.15))
                    .frame(width: 120, height: 120)
                Image(systemName: icon)
                    .font(.system(size: 50))
                    .foregroundStyle(color)
                    .symbolRenderingMode(.hierarchical)
            }
            
            VStack(spacing: 12) {
                Text(title)
                    .font(.system(size: 28, weight: .bold))
                    .multilineTextAlignment(.center)
                
                Text(subtitle)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            
            VStack(alignment: .leading, spacing: 10) {
                ForEach(features, id: \.text) { feature in
                    featureRow(icon: feature.icon, color: color, text: feature.text)
                }
            }
            .padding(.horizontal, 40)
            .padding(.top, 4)
            
            Spacer()
            Spacer()
        }
    }
    
    private func featureRow(icon: String, color: Color, text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 24)
            Text(text)
                .font(.subheadline)
        }
    }
    
    // MARK: - Bottom
    
    private var bottomSection: some View {
        VStack(spacing: 12) {
            if currentPage == totalPages - 1 {
                Button {
                    hasCompletedOnboarding = true
                    dismiss()
                } label: {
                    Text("Get Started")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
            } else {
                Button {
                    withAnimation {
                        currentPage += 1
                    }
                } label: {
                    Text("Continue")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
            }
            
            if currentPage < totalPages - 1 {
                Button {
                    hasCompletedOnboarding = true
                    dismiss()
                } label: {
                    Text("Skip")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

#Preview {
    OnboardingView()
}
