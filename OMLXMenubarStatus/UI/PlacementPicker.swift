import SwiftUI

/// Segmented-style placement picker for the dashboard footer: menubar
/// dropdown, floating window, and the reserved top/side placements.
///
/// `.top` and `.side` render dimmed and disabled until anchored
/// placements land; selecting anything unavailable is a no-op because
/// the buttons are disabled.
struct PlacementPicker: View {
    let selection: WindowPlacement
    let onSelect: (WindowPlacement) -> Void

    var body: some View {
        HStack(spacing: 2) {
            ForEach(WindowPlacement.allCases) { placement in
                segment(placement)
            }
        }
        .padding(2)
        .background(.quaternary.opacity(0.5), in: .capsule)
    }

    private func segment(_ placement: WindowPlacement) -> some View {
        let isSelected = placement == selection && placement.isAvailable
        return Button {
            onSelect(placement)
        } label: {
            Image(systemName: placement.symbolName)
                .font(.system(size: 11, weight: .medium))
                .frame(width: 30, height: 18)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .foregroundStyle(isSelected ? Color.primary : Color.secondary)
        .background(
            isSelected
                ? AnyShapeStyle(Color(nsColor: .controlBackgroundColor))
                : AnyShapeStyle(.clear),
            in: .capsule
        )
        .disabled(!placement.isAvailable)
        .opacity(placement.isAvailable ? 1 : 0.4)
        .help(helpText(placement))
        .accessibilityLabel(accessibilityText(placement))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private func helpText(_ placement: WindowPlacement) -> String {
        placement.isAvailable
            ? placement.accessibilityLabel
            : "\(placement.accessibilityLabel) — coming soon"
    }

    private func accessibilityText(_ placement: WindowPlacement) -> String {
        placement.isAvailable
            ? placement.accessibilityLabel
            : "\(placement.accessibilityLabel) (coming soon)"
    }
}

#if DEBUG
#Preview("Placement picker · menubar") {
    @Previewable @State var placement: WindowPlacement = .menuBar
    PlacementPicker(selection: placement) { placement = $0 }
        .padding()
        .preferredColorScheme(.dark)
}

#Preview("Placement picker · floating") {
    @Previewable @State var placement: WindowPlacement = .floating
    PlacementPicker(selection: placement) { placement = $0 }
        .padding()
        .preferredColorScheme(.dark)
}
#endif