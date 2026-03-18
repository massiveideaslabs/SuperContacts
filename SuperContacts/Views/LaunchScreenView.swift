import SwiftUI

struct LaunchScreenView: View {
    var body: some View {
        ZStack {
            // Gradient background matching app icon
            LinearGradient(
                colors: [
                    Color(red: 0.0, green: 0.75, blue: 0.85),  // Teal
                    Color(red: 1.0, green: 0.55, blue: 0.1)     // Orange
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            
            VStack(spacing: 16) {
                Image(systemName: "person.fill")
                    .font(.system(size: 60, weight: .bold))
                    .foregroundStyle(.white)
                
                Text("Contact Clue")
                    .font(.title.bold())
                    .foregroundStyle(.white)
            }
        }
    }
}
