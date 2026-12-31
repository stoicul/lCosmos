import SwiftUI

public enum ChartMetricMode {
    case cpu
    case memory
    case both
}

public struct PerformanceChartView: View {
    public let samples: [PerformanceSample]
    public var mode: ChartMetricMode = .both
    public var height: CGFloat = 160

    @State private var hoveredIndex: Int? = nil

    public init(samples: [PerformanceSample], mode: ChartMetricMode = .both, height: CGFloat = 160) {
        self.samples = samples
        self.mode = mode
        self.height = height
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if samples.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 28))
                        .foregroundColor(.secondary.opacity(0.4))
                    Text("Gathering performance metrics...")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: height)
                .background(Color.primary.opacity(0.02))
                .cornerRadius(8)
            } else {
                // Header legend
                HStack(spacing: 14) {
                    if mode == .cpu || mode == .both {
                        HStack(spacing: 5) {
                            Circle().fill(Color.orange).frame(width: 8, height: 8)
                            Text("CPU: \(String(format: "%.1f%%", currentCpu)) (Peak: \(String(format: "%.1f%%", peakCpu)))")
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundColor(.primary)
                        }
                    }

                    if mode == .memory || mode == .both {
                        HStack(spacing: 5) {
                            Circle().fill(CosmosTheme.accent).frame(width: 8, height: 8)
                            Text("Memory: \(formattedCurrentMem) (Peak: \(formattedPeakMem))")
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundColor(.primary)
                        }
                    }

                    Spacer()

                    Text("last \(Format.duration(seconds: seconds))")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                // Dual Canvas Timeline Chart
                GeometryReader { geo in
                    ZStack {
                        // Background grid lines
                        VStack(spacing: 0) {
                            Divider().opacity(0.2)
                            Spacer()
                            Divider().opacity(0.2)
                            Spacer()
                            Divider().opacity(0.2)
                        }

                        // Memory Area & Line (Royal Blue)
                        if mode == .memory || mode == .both {
                            metricPath(geo: geo, values: samples.map { Double($0.memoryBytes) }, maxVal: Double(max(1024*1024, peakMemoryBytes)))
                                .fill(
                                    LinearGradient(
                                        colors: [CosmosTheme.accent.opacity(0.25), CosmosTheme.accent.opacity(0.02)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )

                            metricStrokePath(geo: geo, values: samples.map { Double($0.memoryBytes) }, maxVal: Double(max(1024*1024, peakMemoryBytes)))
                                .stroke(CosmosTheme.accent, lineWidth: 2)
                        }

                        // CPU Area & Line (Orange)
                        if mode == .cpu || mode == .both {
                            metricPath(geo: geo, values: samples.map { $0.cpuPercent }, maxVal: max(10.0, peakCpu * 1.1))
                                .fill(
                                    LinearGradient(
                                        colors: [Color.orange.opacity(0.25), Color.orange.opacity(0.02)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )

                            metricStrokePath(geo: geo, values: samples.map { $0.cpuPercent }, maxVal: max(10.0, peakCpu * 1.1))
                                .stroke(Color.orange, lineWidth: 2)
                        }
                    }
                }
                .frame(height: height)
                .background(Color.primary.opacity(0.03))
                .cornerRadius(8)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                )
            }
        }
    }

    private var seconds: Int { Int((samples.last?.timestamp ?? Date()).timeIntervalSince(samples.first?.timestamp ?? Date())) }
    private var currentCpu: Double { samples.last?.cpuPercent ?? 0.0 }
    private var peakCpu: Double { samples.map { $0.cpuPercent }.max() ?? 0.0 }
    private var currentMemoryBytes: UInt64 { samples.last?.memoryBytes ?? 0 }
    private var peakMemoryBytes: UInt64 { samples.map { $0.memoryBytes }.max() ?? 0 }

    private var formattedCurrentMem: String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .memory
        return formatter.string(fromByteCount: Int64(currentMemoryBytes))
    }

    private var formattedPeakMem: String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .memory
        return formatter.string(fromByteCount: Int64(peakMemoryBytes))
    }

    private func metricStrokePath(geo: GeometryProxy, values: [Double], maxVal: Double) -> Path {
        var path = Path()
        guard values.count > 1, maxVal > 0 else { return path }

        let stepX = geo.size.width / CGFloat(values.count - 1)
        let h = geo.size.height

        for (idx, val) in values.enumerated() {
            let normalized = CGFloat(min(1.0, val / maxVal))
            let x = CGFloat(idx) * stepX
            let y = h - (normalized * (h - 8)) - 4

            if idx == 0 {
                path.move(to: CGPoint(x: x, y: y))
            } else {
                path.addLine(to: CGPoint(x: x, y: y))
            }
        }

        return path
    }

    private func metricPath(geo: GeometryProxy, values: [Double], maxVal: Double) -> Path {
        var path = Path()
        guard values.count > 1, maxVal > 0 else { return path }

        let stepX = geo.size.width / CGFloat(values.count - 1)
        let h = geo.size.height

        path.move(to: CGPoint(x: 0, y: h))

        for (idx, val) in values.enumerated() {
            let normalized = CGFloat(min(1.0, val / maxVal))
            let x = CGFloat(idx) * stepX
            let y = h - (normalized * (h - 8)) - 4
            path.addLine(to: CGPoint(x: x, y: y))
        }

        path.addLine(to: CGPoint(x: geo.size.width, y: h))
        path.closeSubpath()
        return path
    }
}
