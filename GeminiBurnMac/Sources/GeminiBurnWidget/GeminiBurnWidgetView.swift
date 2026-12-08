import SwiftUI
import WidgetKit

struct GeminiBurnWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: BurnEntry

    private var statusColor: Color {
        guard entry.isConnected else { return .secondary }
        let pct = entry.stats.today.pct
        if pct >= 70 { return .red }
        if pct >= 50 { return .orange }
        return .green
    }

    private var selectedHistoryDay: SparklineDay? {
        guard let sel = entry.stats.selectedDay, !sel.isEmpty else { return nil }
        return entry.stats.sparkline.first { $0.date == sel && !$0.isToday }
    }

    private func quotaColor(for pct: Double) -> Color {
        if pct >= 70 { return .red }
        if pct >= 50 { return .orange }
        return .green
    }

    private var cleanPaceText: String {
        let raw = entry.stats.pace.label
        return raw
            .replacingOccurrences(of: "🔥", with: "")
            .replacingOccurrences(of: "⚡", with: "")
            .replacingOccurrences(of: "💤", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                smallView
            case .systemMedium:
                mediumView
            case .systemLarge:
                largeView
            case .systemExtraLarge:
                extraLargeView
            default:
                largeView
            }
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }

    // MARK: - Small Widget

    private var smallView: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Image(systemName: "flame.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(statusColor)
                    .widgetAccentable()
                Text("Gemini Burn")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
            }

            Spacer(minLength: 0)

            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text("\(entry.stats.today.reqs)")
                        .font(.system(size: 30, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                        .minimumScaleFactor(0.75)
                        .lineLimit(1)
                    Text("reqs")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text("\(entry.stats.today.totalTokensFmt) tokens")
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            VStack(alignment: .leading, spacing: 4) {
                ProgressView(value: min(max(entry.stats.today.pct, 0), 100), total: 100)
                    .tint(statusColor)
                    .widgetAccentable()

                HStack {
                    Text("\(entry.stats.pace.reqsHour)/h")
                        .font(.caption2.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(Int(entry.stats.today.pct.rounded()))%")
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(statusColor)
                }
            }
        }
    }

    // MARK: - Medium Widget

    private var mediumView: some View {
        HStack(spacing: 14) {
            // Left: Today summary
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: "flame.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(statusColor)
                        .widgetAccentable()
                    Text("Gemini Burn")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(cleanPaceText)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(statusColor)
                }

                Spacer(minLength: 0)

                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            Text("\(entry.stats.today.reqs)")
                                .font(.system(size: 26, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(.primary)
                                .minimumScaleFactor(0.65)
                                .lineLimit(1)
                            Text("reqs")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Text("\(entry.stats.today.totalTokensFmt) tokens")
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .minimumScaleFactor(0.75)
                            .lineLimit(1)
                    }
                    .layoutPriority(1)

                    Spacer(minLength: 4)

                    VStack(alignment: .trailing, spacing: 1) {
                        Text("\(entry.stats.pace.reqsHour) req/h")
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                            .minimumScaleFactor(0.75)
                            .lineLimit(1)
                        Text("\(entry.stats.today.tokensInFmt) in • \(entry.stats.today.tokensOutFmt) out")
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .minimumScaleFactor(0.7)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 0)

                VStack(spacing: 3) {
                    ProgressView(value: min(max(entry.stats.today.pct, 0), 100), total: 100)
                        .tint(statusColor)
                        .widgetAccentable()
                    HStack {
                        Text("\(entry.stats.today.reqs) de \(entry.stats.today.limit) diárias")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(String(format: "%.1f", entry.stats.today.pct))%")
                            .font(.caption2.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(statusColor)
                    }
                }
            }

            Divider()

            // Right: Week & 7-Day Chart
            VStack(alignment: .leading, spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Semana")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                    Text("\(entry.stats.week.reqs) reqs")
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                    Text("\(entry.stats.week.totalTokensFmt) tokens")
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)

                nativeChartBars(height: 36)
            }
            .frame(width: 132)
        }
    }

    // MARK: - Large Widget

    private var largeView: some View {
        VStack(alignment: .leading, spacing: 7) {
            // Header
            HStack(spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: "flame.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(statusColor)
                        .widgetAccentable()
                    Text("Gemini Burn")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                }
                Spacer()
                if let perf = entry.stats.performance {
                    Text("Steps \(perf.stepsCount)")
                        .font(.caption2.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(.quaternary.opacity(0.6), in: Capsule())
                }
                Text(entry.isConnected ? cleanPaceText : "Offline")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(statusColor)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(statusColor.opacity(0.14), in: Capsule())
            }

            // Today + Speed/Cost KPIs
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(entry.stats.today.reqs)")
                            .font(.system(size: 26, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                        Text("reqs hoje")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Text("\(entry.stats.today.totalTokensFmt) (\(entry.stats.today.tokensInFmt) in • \(entry.stats.today.tokensOutFmt) out)")
                        .font(.system(size: 10))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .minimumScaleFactor(0.8)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                VStack(alignment: .trailing, spacing: 1) {
                    if let perf = entry.stats.performance {
                        Text("\(String(format: "%.1f", perf.outputSpeedTokS)) tok/s")
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(.blue)
                        Text("$\(String(format: "%.2f", perf.todayCostUsd)) • \(Int(entry.stats.today.pct.rounded()))%")
                            .font(.system(size: 10, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(statusColor)
                    } else {
                        Text("\(entry.stats.pace.reqsHour)/h")
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                        Text("\(String(format: "%.1f", entry.stats.today.pct))%")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(statusColor)
                    }
                }
            }

            // Context Window Section
            if let ctx = entry.stats.contextWindow {
                Divider()
                contextWindowSection(ctx: ctx, compact: true)
            }

            // Quotas Section (5h & Weekly)
            if let quotas = entry.stats.quotas {
                Divider()
                VStack(alignment: .leading, spacing: 5) {
                    quotaRow(title: "5h (Gemini)", window: quotas.fiveHour, compact: true)
                    quotaRow(title: "Semanal", window: quotas.weekly, compact: true)
                }
            }

            Divider()

            // Compact 7-Day Chart
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    if let hist = selectedHistoryDay {
                        Text("\(hist.label) \(hist.dateShort ?? "")")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.blue)
                        Spacer()
                        Text("\(hist.reqs) reqs • \(hist.tokensFmt) • $\(String(format: "%.2f", hist.costUsd ?? 0))")
                            .font(.system(size: 10, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(.blue)
                            .lineLimit(1)
                    } else {
                        Text("Últimos 7 dias")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(entry.stats.week.reqs) reqs • \(entry.stats.week.totalTokensFmt)")
                            .font(.system(size: 10))
                            .monospacedDigit()
                            .foregroundStyle(.tertiary)
                    }
                }
                nativeChartBars(height: 26)
            }

            // Footer
            HStack {
                Label(entry.stats.session.model, systemImage: "cpu")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                Text(entry.stats.updatedAt)
                    .font(.system(size: 10))
                    .monospacedDigit()
                    .foregroundStyle(.tertiary)
            }
        }
    }

    // MARK: - Extra Large Widget (Desktop Dashboard)

    private var extraLargeView: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Top Bar
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "flame.fill")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(statusColor)
                        .widgetAccentable()
                    Text("Gemini Burn")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text("• \(entry.stats.session.activeConvShort)")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if let perf = entry.stats.performance {
                    Label("Steps (\(perf.stepsCount))", systemImage: "list.bullet.rectangle")
                        .font(.caption.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(.quaternary.opacity(0.6), in: Capsule())
                }

                if let hist = selectedHistoryDay {
                    Link(destination: URL(string: "geminiburn://day/today")!) {
                        HStack(spacing: 4) {
                            Image(systemName: "clock.arrow.circlepath")
                                .font(.caption2.weight(.semibold))
                            Text("Histórico • \(hist.label) \(hist.dateShort ?? "")")
                                .font(.caption.weight(.semibold))
                            Image(systemName: "xmark.circle.fill")
                                .font(.caption2)
                        }
                        .foregroundStyle(.blue)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.blue.opacity(0.14), in: Capsule())
                    }
                } else {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(entry.isConnected ? .green : .secondary)
                            .frame(width: 6, height: 6)
                        Text(entry.isConnected ? "Monitoring" : "Offline")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(entry.isConnected ? .green : .secondary)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background((entry.isConnected ? Color.green : Color.secondary).opacity(0.14), in: Capsule())
                }

                Text(entry.stats.updatedAt)
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.tertiary)
            }

            // 4 KPI Cards Row
            HStack(spacing: 8) {
                if let hist = selectedHistoryDay {
                    let histPct = hist.pct ?? 0.0
                    kpiTile(
                        title: "Tokens (\(hist.label))",
                        value: hist.tokensFmt,
                        unit: hist.dateShort ?? "",
                        accent: .blue
                    )
                    kpiTile(
                        title: "Entrada / Saída",
                        value: hist.tokensInFmt ?? "0",
                        unit: "out \(hist.tokensOutFmt ?? "0")",
                        accent: .teal
                    )
                    kpiTile(
                        title: "Custo (\(hist.label))",
                        value: "$\(String(format: "%.2f", hist.costUsd ?? 0))",
                        unit: "\(hist.reqs) reqs",
                        accent: .primary
                    )
                    kpiTile(
                        title: "Cota Diária",
                        value: "\(hist.reqs)/\(entry.stats.today.limit)",
                        unit: "\(String(format: "%.1f", histPct))%",
                        accent: quotaColor(for: histPct)
                    )
                } else {
                    let perf = entry.stats.performance
                    kpiTile(
                        title: "Output Speed",
                        value: perf != nil ? "\(String(format: "%.1f", perf!.outputSpeedTokS))" : "\(entry.stats.pace.reqsHour)",
                        unit: perf != nil ? "tok/s" : "req/h",
                        accent: .red
                    )
                    kpiTile(
                        title: "Avg Speed",
                        value: perf != nil ? "\(String(format: "%.1f", perf!.avgSpeedTokS))" : "\(entry.stats.today.reqs)",
                        unit: perf != nil ? "tok/s" : "reqs",
                        accent: .blue
                    )
                    kpiTile(
                        title: "Step Cost",
                        value: perf != nil ? "$\(String(format: "%.3f", perf!.stepCostUsd))" : entry.stats.today.totalTokensFmt,
                        unit: perf != nil ? "hoje $\(String(format: "%.2f", perf!.todayCostUsd))" : "tokens",
                        accent: .primary
                    )
                    kpiTile(
                        title: "Cota Diária",
                        value: "\(entry.stats.today.reqs)/\(entry.stats.today.limit)",
                        unit: "\(String(format: "%.1f", entry.stats.today.pct))%",
                        accent: statusColor
                    )
                }
            }

            // Main 2-Column Body
            HStack(alignment: .top, spacing: 14) {
                // Left: Context Window
                VStack(alignment: .leading, spacing: 8) {
                    if let ctx = entry.stats.contextWindow {
                        contextWindowSection(ctx: ctx, compact: false)
                    } else {
                        Text("Aguardando sessão ativa...")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer(minLength: 0)

                    HStack(spacing: 10) {
                        Label(entry.stats.session.model, systemImage: "cpu")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Spacer()
                        Label("\(entry.stats.session.toolsCount) tools", systemImage: "wrench.and.screwdriver")
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

                Divider()

                // Right: Available Quotas + 7-Day Chart
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Quotas Disponíveis")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.primary)
                        Spacer()
                        Text("Google AI")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    if let quotas = entry.stats.quotas {
                        quotaRow(title: "5h (Gemini)", window: quotas.fiveHour, compact: false)
                        quotaRow(title: "Semanal (Gemini)", window: quotas.weekly, compact: false)
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            if let hist = selectedHistoryDay {
                                Text("\(hist.label) (\(hist.dateShort ?? hist.date))")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.blue)
                                Spacer()
                                Text("\(hist.reqs) reqs • \(hist.tokensFmt) • $\(String(format: "%.2f", hist.costUsd ?? 0))")
                                    .font(.caption2.weight(.medium))
                                    .monospacedDigit()
                                    .foregroundStyle(.blue)
                                    .lineLimit(1)
                            } else {
                                Text("Últimos 7 dias")
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                let maxReqs = max(entry.stats.sparkline.map(\.reqs).max() ?? 0, 10)
                                Text("pico: \(maxReqs) reqs")
                                    .font(.caption2)
                                    .monospacedDigit()
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        nativeChartBars(height: 36)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
    }

    // MARK: - Shared Telemetry Subviews

    private func kpiTile(title: String, value: String, unit: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(accent)
                    .minimumScaleFactor(0.75)
                    .lineLimit(1)
                Text(unit)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func contextWindowSection(ctx: ContextWindowStats, compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: compact ? 5 : 7) {
            HStack {
                HStack(spacing: 4) {
                    Image(systemName: "square.stack.3d.up")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.blue)
                    Text("Context Window")
                        .font(compact ? .caption2.weight(.semibold) : .caption.weight(.semibold))
                        .foregroundStyle(.primary)
                }
                Spacer()
                Text("\(ctx.usedFmt) / \(ctx.limitFmt) (\(String(format: "%.1f", ctx.pct))%)")
                    .font(compact ? .system(size: 10, weight: .medium) : .caption2.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            segmentedContextBar(ctx: ctx)

            let b = ctx.breakdown
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    breakdownRow(color: .blue, label: "Assistant", value: b.assistantFmt)
                    breakdownRow(color: .teal, label: "Tool Results", value: b.toolResultsFmt)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 3) {
                    breakdownRow(color: .purple, label: "User Input", value: b.userInputFmt)
                    breakdownRow(color: .orange, label: "Cache Hit", value: "\(String(format: "%.0f", ctx.cacheHitPct))%")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func segmentedContextBar(ctx: ContextWindowStats) -> some View {
        let total = max(Double(ctx.limit), 1)
        let b = ctx.breakdown
        let segments: [(Double, Color)] = [
            (Double(b.assistant) / total, .blue),
            (Double(b.toolResults) / total, .teal),
            (Double(b.userInput) / total, .purple),
            (Double(b.system) / total, .orange)
        ]

        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.quaternary)
                HStack(spacing: 1) {
                    ForEach(Array(segments.enumerated()), id: \.offset) { _, seg in
                        let w = max(0, geo.size.width * CGFloat(min(1.0, seg.0)))
                        if w > 0.5 {
                            Rectangle()
                                .fill(seg.1)
                                .frame(width: w)
                        }
                    }
                }
                .clipShape(Capsule())
            }
        }
        .frame(height: 6)
    }

    private func breakdownRow(color: Color, label: String, value: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2)
                .fill(color)
                .frame(width: 6, height: 6)
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 2)
            Text(value)
                .font(.system(size: 10, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(.primary)
        }
    }

    private func quotaRow(title: String, window: QuotaWindow, compact: Bool) -> some View {
        let barColor: Color = window.pct >= 80 ? .red : (window.pct >= 50 ? .orange : .blue)
        return VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text("\(title) • \(window.tokensFmt) ($\(String(format: "%.2f", window.costUsd)))")
                    .font(.system(size: compact ? 10 : 11, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text("Reset \(window.resetsIn) • \(String(format: "%.1f", window.pct))%")
                    .font(.system(size: compact ? 9 : 10))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            ProgressView(value: min(max(window.pct, 0), 100), total: 100)
                .tint(barColor)
                .scaleEffect(x: 1, y: 0.75, anchor: .center)
        }
    }

    // MARK: - Native Bar Chart

    private func nativeChartBars(height: CGFloat) -> some View {
        let days = entry.stats.sparkline
        let maxReqs = max(days.map(\.reqs).max() ?? 0, 10)

        return HStack(alignment: .bottom, spacing: 4) {
            if days.isEmpty {
                Text("Sem histórico")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, minHeight: height)
            } else {
                ForEach(days) { day in
                    let ratio = CGFloat(day.reqs) / CGFloat(maxReqs)
                    let barH = max(3, ratio * height)
                    let isSelected = selectedHistoryDay?.date == day.date
                    let hasHistorySelection = selectedHistoryDay != nil
                    let barFill: AnyShapeStyle = isSelected
                        ? AnyShapeStyle(Color.blue)
                        : (day.isToday
                            ? AnyShapeStyle(hasHistorySelection ? statusColor.opacity(0.45) : statusColor)
                            : AnyShapeStyle(.quaternary))
                    let labelColor: Color = isSelected ? .blue : (day.isToday ? .primary : .secondary)
                    let labelWeight: Font.Weight = (isSelected || day.isToday) ? .semibold : .regular
                    let targetURL = URL(string: "geminiburn://day/\(day.isToday ? "today" : day.date)")!

                    Link(destination: targetURL) {
                        VStack(spacing: 3) {
                            Spacer(minLength: 0)
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(barFill)
                                .frame(height: barH)
                                .widgetAccentable(isSelected || (day.isToday && !hasHistorySelection))
                            Text(day.label)
                                .font(.system(size: 9, weight: labelWeight))
                                .foregroundStyle(labelColor)
                                .minimumScaleFactor(0.65)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentShape(Rectangle())
                    }
                }
            }
        }
        .frame(height: height + 14)
    }
}
