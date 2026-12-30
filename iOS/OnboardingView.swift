import SwiftUI

struct OnboardingView: View {
    @ObservedObject var model: AppModel
    @State private var page = 0

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            AmbientGlow()

            VStack(spacing: 0) {
                TabView(selection: $page) {
                    OnboardingPage(
                        icon: nil,
                        title: "Exams hit your body before your mind notices.",
                        bodyText: "Your heart races, your breathing gets shallow, and the answer you knew is suddenly gone."
                    )
                    .tag(0)

                    OnboardingPage(
                        icon: "applewatch",
                        title: "Resonance notices first.",
                        bodyText: "It watches heart rate and heart rate variability from your Apple Watch. When stress spikes, it starts a two-minute reset."
                    )
                    .tag(1)

                    OnboardingPage(
                        icon: "wind",
                        title: "Breathe, ground, walk in ready.",
                        bodyText: "Follow the flower, or close your eyes and follow the tone. It rises as you breathe in and falls as you breathe out."
                    )
                    .tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.easeInOut, value: page)

                StepDots(current: page + 1, total: 3)
                    .padding(.bottom, 28)

                VStack(spacing: 12) {
                    if page < 2 {
                        Button {
                            withAnimation { page += 1 }
                        } label: {
                            PrimaryButtonLabel(title: "Continue")
                        }
                        .buttonStyle(.pressable)
                    } else {
                        Button {
                            model.finishOnboarding(with: .health)
                        } label: {
                            PrimaryButtonLabel(title: "Connect Apple Health", icon: "heart.fill")
                        }
                        .buttonStyle(.pressable)

                        Button {
                            model.finishOnboarding(with: .demo)
                        } label: {
                            SecondaryButtonLabel(title: "Try with demo data")
                        }
                        .buttonStyle(.pressable)
                    }
                }
                .padding(.horizontal, Theme.hPad)
                .padding(.bottom, 16)
                .frame(height: 140, alignment: .top)
            }
        }
    }
}

private struct OnboardingPage: View {
    let icon: String?
    let title: String
    let bodyText: String

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()

            Group {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 34, weight: .light))
                        .foregroundStyle(Color.white)
                } else {
                    BloomMark()
                        .frame(width: 64, height: 64)
                }
            }
            .frame(height: 64, alignment: .leading)

            Text(title)
                .font(display(32))
                .foregroundStyle(Color.white)
                .fixedSize(horizontal: false, vertical: true)

            Text(bodyText)
                .font(.system(size: 17))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer()
            Spacer()
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
