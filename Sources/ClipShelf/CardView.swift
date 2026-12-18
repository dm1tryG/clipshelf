import AppKit
import ClipKit
import SwiftUI

struct CardView: View {
    let clip: Clip
    let index: Int
    let isSelected: Bool
    let media: MediaStore
    /// Panel open time; the "5 minutes ago" line is counted from it.
    let now: Date
    /// Board color for the header; nil uses the source app color.
    var accent: Color?

    var body: some View {
        let app = AppInfo.shared.info(for: clip.sourceApp)
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(typeTitle).font(.system(size: 13, weight: .semibold))
                    Text(Self.relative.localizedString(for: min(clip.createdAt, now), relativeTo: now))
                        .font(.system(size: 11))
                        .opacity(0.85)
                }
                Spacer()
                if let icon = app.icon {
                    Image(nsImage: icon).resizable().frame(width: 30, height: 30)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 54)
            .background(accent ?? app.color)
            .foregroundStyle(.white)

            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .clipped()

            HStack {
                Text(detail).lineLimit(1)
                Spacer()
                if index < 9 { Text("⌘\(index + 1)") }
            }
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 12)
            .padding(.bottom, 9)
            .padding(.top, 4)
        }
        .frame(width: 232, height: 252)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(isSelected ? Color.accentColor : Color.primary.opacity(0.1), lineWidth: isSelected ? 3 : 1)
        )
        .scaleEffect(isSelected ? 1 : 0.97)
        .animation(.easeOut(duration: 0.12), value: isSelected)
    }

    private static let relative: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.dateTimeStyle = .named
        formatter.unitsStyle = .full
        return formatter
    }()

    private var typeTitle: String {
        switch clip.kind {
        case .text: "Text"
        case .image: "Image"
        case .link: "Link"
        case .file: "File"
        }
    }

    @ViewBuilder
    private var content: some View {
        switch clip.kind {
        case .text(let text):
            Text(text.prefix(800))
                .font(.system(size: 13))
                .foregroundStyle(.primary)
                .lineLimit(9)
                .padding(12)
        case .image(let url):
            if let image = media.thumbnails[url]?.image {
                Color.clear
                    .overlay(Image(nsImage: image).resizable().scaledToFill())
                    .clipped()
            } else {
                placeholder(.image)
                    .onAppear { media.loadThumbnail(url) }
            }
        case .link(let url):
            LinkCardBody(url: url, media: media)
        case .file(let url):
            VStack(spacing: 8) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                    .resizable()
                    .frame(width: 64, height: 64)
                Text(url.lastPathComponent)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(10)
        }
    }

    private func placeholder(_ icon: Lucide) -> some View {
        LucideIcon(icon: icon, size: 30)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var detail: String {
        switch clip.kind {
        case .text(let text): "\(text.count) characters"
        case .image(let url):
            if let thumbnail = media.thumbnails[url] {
                "\(thumbnail.width) × \(thumbnail.height)"
            } else {
                "Image"
            }
        case .link(let url): url.host() ?? url.absoluteString
        case .file(let url): url.deletingLastPathComponent().path
        }
    }
}

struct LinkCardBody: View {
    let url: URL
    let media: MediaStore

    var body: some View {
        let preview = media.previews[url]
        VStack(alignment: .leading, spacing: 8) {
            if let image = preview?.image {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity)
                    .frame(height: 108)
                    .clipped()
            } else {
                LucideIcon(icon: .link, size: 26)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 70)
            }
            Text(preview?.title ?? url.absoluteString)
                .font(.system(size: 13, weight: preview?.title == nil ? .regular : .semibold))
                .foregroundStyle(.primary)
                .lineLimit(3)
                .padding(.horizontal, 12)
        }
        .onAppear { media.loadPreview(url) }
    }
}
