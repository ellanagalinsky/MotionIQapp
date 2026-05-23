import SwiftUI

struct BodyMapView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = BodyMapViewModel()
    
    var body: some View {
        ScrollView {
            VStack(spacing: MIQSpacing.lg) {
                // Front/Back toggle
                BodySideToggle(showFront: $viewModel.showFront)
                    .padding(.horizontal, MIQSpacing.xl)
                
                // Body diagram
                BodyDiagramView(
                    showFront: viewModel.showFront,
                    selectedPart: viewModel.selectedPart,
                    injuredParts: viewModel.injuredPartsMap,
                    onTapPart: { part in viewModel.selectPart(part) }
                )
                .padding(.horizontal, MIQSpacing.lg)
                
                // Tap hint
                if viewModel.selectedPart == nil && viewModel.injuries.isEmpty {
                    Text("Tap a body region to see muscle groups, exercises, and injuries")
                        .font(MIQTypography.caption)
                        .foregroundStyle(MIQColors.tertiaryText)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, MIQSpacing.lg)
                }
                
                // Region detail panel (shown when a region is tapped)
                if let region = viewModel.selectedRegion {
                    RegionDetailPanel(
                        region: region,
                        onAddInjury: { viewModel.openInjuryDetail() }
                    )
                    .padding(.horizontal, MIQSpacing.md)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                
                // Current injuries list (always visible if injuries exist)
                if !viewModel.injuries.isEmpty {
                    VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                        MIQSectionHeader(title: "Current Injuries")
                        
                        ForEach(viewModel.injuries) { injury in
                            Button {
                                viewModel.selectedPart = injury.bodyPart
                                viewModel.showingInjuryDetail = true
                            } label: {
                                HStack(spacing: MIQSpacing.sm) {
                                    Circle()
                                        .fill(injury.severity.color)
                                        .frame(width: 12, height: 12)
                                    
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(injury.bodyPart.displayName)
                                            .font(MIQTypography.headline)
                                            .foregroundStyle(MIQColors.primaryText)
                                        
                                        HStack(spacing: MIQSpacing.xxs) {
                                            Image(systemName: injury.severity.icon)
                                                .font(.caption2)
                                            Text(injury.severity.displayName)
                                                .font(MIQTypography.caption)
                                        }
                                        .foregroundStyle(MIQColors.secondaryText)
                                    }
                                    
                                    Spacer()
                                    
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundStyle(MIQColors.tertiaryText)
                                }
                                .miqCard()
                            }
                        }
                    }
                    .padding(.horizontal, MIQSpacing.md)
                }
            }
            .padding(.vertical, MIQSpacing.md)
        }
        .scrollContentBackground(.hidden)
        .navigationTitle("Body Map")
        #if os(iOS)
        .toolbarBackground(.hidden, for: .navigationBar)
        #endif
        .background(DesignSystem.Colors.background.ignoresSafeArea())
        .onAppear {
            viewModel.allExercises = appState.allExercises
            viewModel.loadUserInjuries(from: appState.currentUser)
            viewModel.onInjuriesChanged = { [appState] injuries in
                appState.updateUserInjuries(injuries)
            }
        }
        .sheet(isPresented: $viewModel.showingInjuryDetail) {
            if let part = viewModel.selectedPart {
                InjuryDetailSheet(
                    bodyPart: part,
                    existingInjury: viewModel.injuryFor(part),
                    onSave: { injury in viewModel.saveInjury(injury) },
                    onRemove: { viewModel.removeInjury(for: part) }
                )
            }
        }
    }
}

#Preview {
    NavigationStack {
        BodyMapView()
    }
    .environment(AppState())
}
