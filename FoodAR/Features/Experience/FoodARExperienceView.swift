import Combine
import SwiftUI
import UIKit

/// Root screen: opens straight into the demo restaurant (lead-owned integration).
struct FoodARExperienceView: View {
    @State private var model = ExperienceViewModel()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flashOpacity: Double = 0

    var body: some View {
        content
            .task {
                model.reduceMotion = reduceMotion
                await model.start()
            }
            .onChange(of: scenePhase) { _, phase in model.scenePhaseChanged(phase) }
            .onChange(of: reduceMotion) { _, value in model.reduceMotion = value }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
                model.handleMemoryWarning()
            }
            .sheet(isPresented: $model.isShowingDetails) {
                if let card = model.cardModel {
                    DishDetailsSheet(dish: card.dish, priceText: card.priceText, sizeText: card.sizeText)
                        .presentationDetents([.medium, .large])
                        .presentationDragIndicator(.visible)
                }
            }
            .sensoryFeedback(.impact(weight: .light), trigger: model.placementFeedback)
            .sensoryFeedback(.selection, trigger: model.selectionFeedback)
            .sensoryFeedback(.impact(weight: .medium), trigger: model.shutterFeedback)
            .preferredColorScheme(model.mode == .ar && model.loadState == .ready ? .dark : .light)
    }

    @ViewBuilder
    private var content: some View {
        switch model.loadState {
        case .loading:
            ZStack {
                FoodARTheme.cream.ignoresSafeArea()
                ProgressView()
            }
        case .failed(let message):
            MenuUnavailableView(message: message, onRetry: { model.retryMenuLoad() })
        case .ready:
            if let card = model.cardModel {
                switch model.mode {
                case .ar:
                    arScreen(card: card)
                case .menuPreview:
                    MenuFallbackView(
                        restaurantName: model.restaurantName,
                        notice: model.previewNotice,
                        card: card,
                        onPrevious: { model.showPrevious() },
                        onNext: { model.showNext() },
                        onDetails: { model.showDetails() },
                        onTryAR: model.canTryAR ? { model.tryAR() } : nil,
                        onOpenSettings: model.showsSettingsAction ? { openSettings() } : nil
                    )
                }
            }
        }
    }

    // MARK: AR screen

    private func arScreen(card: DishCardModel) -> some View {
        ZStack {
            cameraLayer

            // Non-control camera viewport: tap places at the reticle, horizontal swipe browses.
            Color.clear
                .contentShape(Rectangle())
                .ignoresSafeArea()
                .onTapGesture { model.placeDish() }
                .onHorizontalSwipe(onLeft: { model.showNext() }, onRight: { model.showPrevious() })
                .allowsHitTesting(model.capture == .idle)
                .accessibilityHidden(true)

            VStack(spacing: 12) {
                if model.isRecordingClip {
                    // Like Camera while recording: only the timer; the whole frame is visible.
                    RecordingIndicator(secondsRemaining: model.recordingSecondsRemaining)
                        .padding(.top, 4)
                        .frame(minHeight: FoodARTheme.minTouchTarget)
                        .transition(.opacity)
                } else {
                    // Actions live in the thumb zone (PlacedActionBar); the header stays quiet.
                    RestaurantHeader(
                        name: model.restaurantName,
                        showsReposition: false,
                        onReposition: { model.reposition() }
                    )
                    .overlay(alignment: .trailing) {
                        if !model.tableFriends.isEmpty {
                            TablePresencePill(names: model.tableFriends)
                                .transition(.opacity)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                }

                Spacer(minLength: 0)

                if model.placement != .placed {
                    PlacementReticle(isReady: model.placement == .ready)
                        .onGeometryChange(for: CGPoint.self) { proxy in
                            let frame = proxy.frame(in: .global)
                            return CGPoint(x: frame.midX, y: frame.midY)
                        } action: { center in
                            model.updateReticle(globalCenter: center)
                        }
                }

                Spacer(minLength: 0)

                if model.isRecordingClip {
                    if let status = model.statusText {
                        StatusPill(text: status, showsProgress: model.showsStatusProgress)
                            .padding(.bottom, 24)
                    }
                } else {
                    bottomControls(card: card)
                        .layoutPriority(1)
                }
            }
            .padding(.bottom, 8)
            .animation(FoodARTheme.transition(reduceMotion: reduceMotion), value: model.isRecordingClip)

            // Shutter flash for photos (skipped with Reduce Motion; the haptic still confirms).
            Color.white
                .ignoresSafeArea()
                .opacity(flashOpacity)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .onChange(of: model.photoFlash) { _, _ in
            guard !reduceMotion else { return }
            flashOpacity = 0.55
            withAnimation(.easeOut(duration: 0.25)) { flashOpacity = 0 }
        }
    }

    @ViewBuilder
    private var cameraLayer: some View {
        if let controller = model.sceneController {
            ARViewContainer(controller: controller)
                .ignoresSafeArea()
                .onGeometryChange(for: CGRect.self) { proxy in
                    proxy.frame(in: .global)
                } action: { frame in
                    model.updateARViewFrame(frame)
                }
        } else {
            Color.black.ignoresSafeArea()
        }
    }

    private func bottomControls(card: DishCardModel) -> some View {
        VStack(spacing: 10) {
            if let message = model.issueMessage {
                DishLoadErrorBanner(
                    message: message,
                    onRetry: { model.retryIssue() },
                    onSkip: model.canSkipIssue ? { model.skipIssue() } : nil
                )
            } else if let status = model.statusText {
                StatusPill(text: status, showsProgress: model.showsStatusProgress)
            }

            if model.placement != .placed {
                PlaceDishButton(
                    isEnabled: model.placement == .ready && !model.isPlacing,
                    action: { model.placeDish() }
                )
            } else {
                PlacedActionBar(
                    isShareEnabled: model.canShare,
                    restaurantName: model.restaurantName,
                    onReposition: { model.reposition() },
                    onSharePhoto: { model.sharePhoto() },
                    onShareClip: { model.shareClip() },
                    onShareRestaurant: { model.shareRestaurantLink() }
                )
                .transition(.opacity)
            }

            DishCard(
                model: card,
                onPrevious: { model.showPrevious() },
                onNext: { model.showNext() },
                onDetails: { model.showDetails() }
            )

            if model.placement != .placed {
                BrowseWithoutARButton(action: { model.browseWithoutAR() })
            }
        }
        .padding(.horizontal, 14)
    }

    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

/// Shown only if the bundled manifest itself cannot be read.
private struct MenuUnavailableView: View {
    let message: String
    let onRetry: () -> Void

    var body: some View {
        ZStack {
            FoodARTheme.cream.ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: "fork.knife")
                    .font(.largeTitle)
                    .foregroundStyle(FoodARTheme.forest)
                    .accessibilityHidden(true)
                Text("Menu unavailable")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(FoodARTheme.charcoal)
                Text(message)
                    .font(.body)
                    .foregroundStyle(FoodARTheme.secondary)
                    .multilineTextAlignment(.center)
                Button("Try again", action: onRetry)
                    .buttonStyle(.borderedProminent)
                    .tint(FoodARTheme.forest)
                    .frame(minHeight: 44)
            }
            .padding(24)
        }
    }
}
