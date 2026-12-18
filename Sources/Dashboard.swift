import SwiftUI

enum Ink {
    static let base = Color(red: 0.091, green: 0.09, blue: 0.12)
    static let paper = Color(red: 0.98, green: 0.97, blue: 0.94)
    static let lilac = Color(red: 0.74, green: 0.68, blue: 1.0)
    static let mint = Color(red: 0.64, green: 0.95, blue: 0.78)
    static let muted = Color(red: 0.73, green: 0.72, blue: 0.78)
}

struct SoundWave: View {
    let pulse: Double
    let tint: Color

    var body: some View {
        Canvas { context, size in
            let mid = size.width / 2
            let center = size.height / 2
            for i in 0..<18 {
                let t = Double(i)
                let factor = (1 - 0.043 * t) * (0.32 + abs(sin(1.24 * t + 0.9 + pulse)) * 0.68)
                let h = 4 + (34 + 39 * pulse) * factor
                for direction in [-1.0, 1.0] {
                    let x = mid + direction * (47 + 6.4 * t)
                    let rect = CGRect(x: x - 1.75, y: center - h / 2, width: 3.5, height: h)
                    let path = Path(roundedRect: rect, cornerRadius: 2)
                    context.fill(path, with: .color(tint.opacity((0.93 - 0.042 * t))))
                }
            }
        }
        .overlay {
            Image(systemName: "pawprint.fill")
                .font(.system(size: 46, weight: .semibold))
                .foregroundStyle(Ink.base)
                .frame(width: 72, height: 72)
                .background(tint, in: Circle())
                .rotationEffect(.degrees(-11 + pulse * 17))
                .offset(y: -pulse * 9)
        }
        .frame(height: 106)
        .accessibilityHidden(true)
    }
}

struct StartStyle: ButtonStyle {
    let active: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(active ? Ink.paper : Ink.base)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(active ? Color.white.opacity(0.13) : Ink.mint, in: RoundedRectangle(cornerRadius: 13))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
    }
}

struct Dashboard: View {
    @ObservedObject var model: Conductor

    @State private var tuning = false

    private var startLabel: String {
        return model.enabled ? "Stop listening" : "Start listening"
    }

    private var startIcon: String {
        return model.enabled ? "pause.fill" : "play.fill"
    }

    private var heading: some View {
        HStack {
            Text("Codey Dance")
                .font(.system(size: 16, weight: .bold, design: .rounded))
            Spacer()
            Button {
                tuning = true
            } label: {
                Label("Position", systemImage: "move.3d")
            }
            .buttonStyle(.plain)
            .popover(isPresented: $tuning, arrowEdge: .bottom) {
                Placement(model: model)
                    .onAppear { model.adjust(true) }
                    .onDisappear { model.adjust(false) }
            }
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Ink.muted)
        }
    }

    private var motion: some View {
        VStack(spacing: 7) {
            HStack {
                Text("Dance energy")
                    .font(.system(size: 13, weight: .medium))
                Spacer()
                Text("\(Int((model.amount * 100).rounded()))%")
                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                    .foregroundStyle(Ink.lilac)
            }
            Slider(value: $model.amount, in: 0.45...1.35, step: 0.05)
                .tint(Ink.lilac)
                .controlSize(.small)
                .accessibilityLabel("Dance energy")
                .accessibilityValue("\(Int((model.amount * 100).rounded())) percent")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .background(Color.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 14))
    }

    private var controls: some View {
        VStack(spacing: 15) {
            Button(action: model.toggle) {
                Label(startLabel, systemImage: startIcon)
            }
            .buttonStyle(StartStyle(active: model.enabled))
            HStack(spacing: 24) {
                Button(action: model.preview) {
                    Label("Preview dance", systemImage: "arrow.up.and.down")
                }
                .disabled(!model.found)

                Button {
                    Conductor.settings("Privacy_ScreenCapture")
                } label: {
                    Label("Audio settings", systemImage: "slider.horizontal.3")
                }
            }
            .foregroundStyle(Ink.lilac)
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .medium))
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            heading
            SoundWave(pulse: model.pulse, tint: model.enabled || model.phase == .preview ? Ink.mint : Ink.lilac)
                .padding(.top, 8)
            Text(model.phase.title)
                .font(.system(size: 25, weight: .bold, design: .rounded))
            Text(model.phase.detail)
                .font(.system(size: 13))
                .lineSpacing(3)
                .foregroundStyle(Ink.muted)
                .multilineTextAlignment(.center)
                .frame(width: 320, height: 66, alignment: .top)
                .padding(.top, 8)
            motion
                .padding(.top, 6)
            controls
                .padding(.top, 16)
            Text("Local audio only. No microphone or saved sound.")
                .font(.system(size: 11))
                .foregroundStyle(Ink.muted)
                .padding(.top, 19)
        }
        .padding(.horizontal, 26)
        .padding(.top, 28)
        .padding(.bottom, 22)
        .frame(width: 398)
        .foregroundStyle(Ink.paper)
        .background(Ink.base.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }
}

struct Placement: View {
    @ObservedObject var model: Conductor

    private func adjust(_ title: String, _ value: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
        VStack(spacing: 4) {
            HStack {
                Text(title)
                Spacer()
                Text(String(Int(value.wrappedValue))).monospacedDigit()
            }
            Slider(value: value, in: range, step: 1)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Fit the dance to Codey").font(.headline)
                Spacer()
                Button("Reset", action: model.reset)
            }
            adjust("Horizontal offset", $model.dx, -140...140)
            adjust("Vertical offset", $model.dy, -170...170)
            adjust("Size", $model.size, 64...240)
            Text("Choose None under Mini & Pets in ChatGPT to keep just one Codey above the controls.")
                .fixedSize(horizontal: false, vertical: true)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .tint(Ink.lilac)
        .padding(20)
        .frame(width: 290)
        .preferredColorScheme(.dark)
    }
}
