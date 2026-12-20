import NotchMioCore
import SwiftUI

/// Draws the black island at the size of the current presentation and its content inside it.
struct NotchRootView: View {
    @ObservedObject var viewModel: NotchViewModel

    private var presentation: NotchPresentation { viewModel.presentation }
    private var isExpanded: Bool { presentation == .expanded }
    private var topRadius: CGFloat { viewModel.metrics.hasPhysicalNotch ? (isExpanded ? 14 : 6) : 0 }
    private var bottomRadius: CGFloat { isExpanded ? 30 : 12 }

    var body: some View {
        let size = viewModel.size
        let physical = viewModel.metrics.hasPhysicalNotch
        let shape = physical
            ? AnyShape(NotchShape(topRadius: topRadius, bottomRadius: bottomRadius))
            : AnyShape(RoundedRectangle(cornerRadius: isExpanded ? 24 : size.height / 2, style: .continuous))
        // The flared top corners sit outside the body, so the shape is wider than the content.
        let shapeWidth = size.width + topRadius * 2

        ZStack(alignment: .top) {
            shape
                .fill(Color.black)
                .frame(width: shapeWidth, height: size.height)
                .shadow(color: .black.opacity(isExpanded ? 0.45 : (physical ? 0 : 0.22)), radius: isExpanded ? 14 : 3, y: isExpanded ? 6 : 1)

            content
                .frame(width: size.width, height: size.height, alignment: .top)
                .padding(.horizontal, topRadius)
                .frame(width: shapeWidth, height: size.height)
                .clipShape(shape)
        }
        .overlay {
            if !physical {
                shape.stroke(.white.opacity(0.26), lineWidth: 1)
                    .allowsHitTesting(false)
            }
        }
        .padding(.top, viewModel.metrics.topInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea()
        .environment(\.colorScheme, .dark)
        .foregroundStyle(.white)
        .animation(.spring(response: 0.36, dampingFraction: 0.82), value: presentation)
        .animation(.spring(response: 0.36, dampingFraction: 0.82), value: viewModel.metrics)
    }

    @ViewBuilder
    private var content: some View {
        let metrics = viewModel.metrics
        switch presentation {
        case .idle:
            if metrics.hasPhysicalNotch {
                Color.clear
            } else {
                HStack(spacing: 4) {
                    Image(systemName: "waveform").foregroundStyle(.mint)
                    Text("NotchMio")
                }
                .font(.system(size: min(12, metrics.notchSize.height * 0.5), weight: .semibold, design: .rounded))
                .frame(maxHeight: .infinity)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("NotchMio")
            }
        case .compact(.music):
            CompactMusicView(metrics: metrics)
                .transition(.blurReplace)
        case .compact(.timer):
            CompactTimerView(metrics: metrics)
                .transition(.blurReplace)
        case .hud:
            HUDView(metrics: metrics)
                .transition(.blurReplace)
        case .expanded:
            ExpandedView(viewModel: viewModel)
                .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
        }
    }
}
