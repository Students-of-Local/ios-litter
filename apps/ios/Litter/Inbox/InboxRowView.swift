import SwiftUI

struct InboxRowView: View {
    let entry: InboxRow
    let showsHost: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Design.Space.small) {
            StatusGlyph(row: entry.row)
            VStack(alignment: .leading, spacing: Design.Space.hair) {
                Text(verbatim: entry.row.title.orUntitled)
                    .font(Design.Face.title)
                    .fontWeight(entry.row.unread ? .semibold : .regular)
                    .lineLimit(2)
                details
            }
            Spacer(minLength: Design.Space.small)
            RowTime(row: entry.row)
        }
        .padding(.vertical, Design.Space.hair)
        .frame(minHeight: Design.Size.touch)
        .accessibilityElement(children: .combine)
    }

    private var details: some View {
        HStack(spacing: Design.Space.small) {
            Text(verbatim: place)
                .font(Design.Face.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
            if entry.row.additions > 0 || entry.row.deletions > 0 {
                LineCounts(additions: entry.row.additions, deletions: entry.row.deletions)
                    .layoutPriority(1)
            }
        }
    }

    private var place: String {
        [entry.projectName, entry.row.branch, showsHost ? entry.hostName : nil]
            .compactMap(\.self)
            .joined(separator: " \u{00B7} ")
    }
}

private struct StatusGlyph: View {
    let row: Row
    @ScaledMetric(relativeTo: .caption) private var side = Design.Size.mark

    var body: some View {
        glyph
            .font(Design.Face.caption)
            .frame(width: side)
    }

    @ViewBuilder private var glyph: some View {
        if let mark = row.status.mark {
            Image(systemName: mark.symbol)
                .foregroundStyle(mark.color)
                .accessibilityLabel(mark.title)
        } else if row.unread {
            Image(systemName: "circle.fill")
                .imageScale(.small)
                .foregroundStyle(Design.running)
                .accessibilityLabel("Unread")
        } else if row.shelf == .pinned {
            Image(systemName: "pin")
                .foregroundStyle(.secondary)
                .accessibilityLabel("Pinned")
        } else {
            Color.clear
                .frame(height: 1)
                .accessibilityHidden(true)
        }
    }
}

private struct RowTime: View {
    let row: Row

    var body: some View {
        time
            .font(Design.Face.numbers)
            .foregroundStyle(.secondary)
    }

    @ViewBuilder private var time: some View {
        if row.status == .working, let since = row.since {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                Text(verbatim: Format.elapsed(since: since, now: context.date))
            }
        } else if row.shelf == .snoozed, let until = row.snoozedUntil {
            TimelineView(.everyMinute) { context in
                Text(verbatim: Format.remaining(until: until, now: context.date))
            }
        } else {
            TimelineView(.everyMinute) { context in
                Text(verbatim: Format.age(row.updatedAt, now: context.date))
            }
        }
    }
}
