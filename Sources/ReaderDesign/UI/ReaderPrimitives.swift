import SwiftUI
import UIKit

public struct ReaderOverlayState: Sendable, Equatable {
    public let passiveVisible: Bool
    public let foregroundOccupied: Bool

    public init(passiveVisible: Bool = false, foregroundOccupied: Bool = false) {
        self.passiveVisible = passiveVisible
        self.foregroundOccupied = foregroundOccupied
    }

    public init(isPresented: Bool, suspendsUnderlyingContent: Bool) {
        self.init(passiveVisible: isPresented && !suspendsUnderlyingContent,
                  foregroundOccupied: suspendsUnderlyingContent)
    }

    public static let hidden = Self()
    public static let passive = Self(passiveVisible: true)
    public static let foreground = Self(foregroundOccupied: true)

    public var showsPassiveOverlay: Bool { passiveVisible && !foregroundOccupied }
}

public enum ReaderMotion {
    public static func overlayDuration(reduceMotion: Bool) -> TimeInterval {
        Double(reduceMotion ? ReaderDesignMetrics.reducedMotionFadeMillis :
            ReaderDesignMetrics.navigationPopMillis) / 1_000
    }

    public static func overlayAnimation(reduceMotion: Bool) -> Animation {
        let duration = overlayDuration(reduceMotion: reduceMotion)
        return reduceMotion ? .linear(duration: duration) : .easeOut(duration: duration)
    }
}

public struct ReaderButton: View {
    public enum Kind: Sendable { case filled, quiet, destructive }

    private let title: String
    private let systemImage: String?
    private let kind: Kind
    private let fillsWidth: Bool
    private let action: () -> Void
    @Environment(\.readerTheme) private var theme

    public init(_ title: String, systemImage: String? = nil, kind: Kind = .filled,
                fillsWidth: Bool = false,
                action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.kind = kind
        self.fillsWidth = fillsWidth
        self.action = action
    }

    public var body: some View {
        Button(role: kind == .destructive ? .destructive : nil, action: action) {
            Group {
                if let systemImage {
                    Label(title, systemImage: systemImage)
                } else {
                    Text(title)
                }
            }
            .frame(maxWidth: fillsWidth ? .infinity : nil)
            .frame(minWidth: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                   minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
            .padding(.horizontal, CGFloat(ReaderDesignMetrics.controlInlineSpacing))
        }
        .buttonStyle(.plain)
        .foregroundStyle(kind == .filled ? theme.onAccent : kind == .destructive ? theme.danger : theme.primaryText)
        .background(kind == .filled ? theme.accentFill : .clear, in: Capsule())
        .overlay(Capsule().stroke(kind == .filled ? .clear : theme.outline, lineWidth: kind == .filled ? 0 : 1))
        // UI_POLISH_SLOT: button-press-decoration
        .contentShape(Rectangle())
    }
}

public struct ReaderCard<Content: View>: View {
    private let content: Content
    private let padding: CGFloat
    @Environment(\.readerTheme) private var theme

    public init(padding: CGFloat = CGFloat(ReaderDesignMetrics.cardPadding),
                @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }

    public var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.surface, in: RoundedRectangle(cornerRadius: CGFloat(ReaderDesignMetrics.cardRadius)))
            .overlay(RoundedRectangle(cornerRadius: CGFloat(ReaderDesignMetrics.cardRadius)).stroke(theme.outline, lineWidth: 1))
    }
}

public struct ReaderSearchField: View {
    @Binding private var text: String
    private let prompt: String
    private let onSubmit: (() -> Void)?
    private let accessibilityIdentifier: String?

    public init(text: Binding<String>, prompt: String = "搜索",
                onSubmit: (() -> Void)? = nil,
                accessibilityIdentifier: String? = nil) {
        _text = text
        self.prompt = prompt
        self.onSubmit = onSubmit
        self.accessibilityIdentifier = accessibilityIdentifier
    }

    public var body: some View {
        ReaderTextField(text: $text, prompt: prompt, systemImage: "magnifyingglass",
                        onSubmit: onSubmit, submitLabel: .search, showsClearButton: true,
                        accessibilityIdentifier: accessibilityIdentifier)
            .accessibilityLabel(prompt)
    }
}

public struct ReaderTextField: View {
    @Binding private var text: String
    private let prompt: String
    private let systemImage: String?
    private let isSecure: Bool
    private let axis: Axis
    private let lineLimit: ClosedRange<Int>?
    private let keyboardType: UIKeyboardType
    private let textContentType: UITextContentType?
    private let onSubmit: (() -> Void)?
    private let submitLabel: SubmitLabel
    private let showsClearButton: Bool
    private let accessibilityIdentifier: String?
    @FocusState private var focused: Bool
    @Environment(\.readerTheme) private var theme

    public init(
        text: Binding<String>,
        prompt: String,
        systemImage: String? = nil,
        isSecure: Bool = false,
        axis: Axis = .horizontal,
        lineLimit: ClosedRange<Int>? = nil,
        keyboardType: UIKeyboardType = .default,
        textContentType: UITextContentType? = nil,
        onSubmit: (() -> Void)? = nil,
        submitLabel: SubmitLabel = .return,
        showsClearButton: Bool = false,
        accessibilityIdentifier: String? = nil
    ) {
        _text = text
        self.prompt = prompt
        self.systemImage = systemImage
        self.isSecure = isSecure
        self.axis = axis
        self.lineLimit = lineLimit
        self.keyboardType = keyboardType
        self.textContentType = textContentType
        self.onSubmit = onSubmit
        self.submitLabel = submitLabel
        self.showsClearButton = showsClearButton
        self.accessibilityIdentifier = accessibilityIdentifier
    }

    public var body: some View {
        HStack(spacing: 8) {
            if let systemImage {
                Image(systemName: systemImage).accessibilityHidden(true)
            }
            field
                .textFieldStyle(.plain)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(keyboardType)
                .textContentType(textContentType)
                .submitLabel(submitLabel)
                .focused($focused)
                .onSubmit { onSubmit?() }
                .modifier(ReaderOptionalAccessibilityIdentifier(identifier: accessibilityIdentifier))
                .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
            if showsClearButton, !isSecure, !text.isEmpty {
                Button {
                    text = ""
                    focused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .frame(
                            minWidth: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                            minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget)
                        )
                }
                .buttonStyle(.plain)
                .foregroundStyle(theme.secondaryText)
                .accessibilityLabel("清空输入")
            }
        }
        .padding(.horizontal, CGFloat(ReaderDesignMetrics.spaceSmall))
        .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
        .background(
            theme.field,
            in: RoundedRectangle(cornerRadius: CGFloat(ReaderDesignMetrics.inputRadius))
        )
        .overlay {
            RoundedRectangle(cornerRadius: CGFloat(ReaderDesignMetrics.inputRadius))
                .stroke(theme.outline, lineWidth: 1)
        }
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var field: some View {
        if isSecure {
            SecureField(prompt, text: $text)
        } else if let lineLimit {
            TextField(prompt, text: $text, axis: axis)
                .lineLimit(lineLimit)
        } else {
            TextField(prompt, text: $text, axis: axis)
        }
    }
}

private struct ReaderOptionalAccessibilityIdentifier: ViewModifier {
    let identifier: String?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let identifier {
            content.accessibilityIdentifier(identifier)
        } else {
            content
        }
    }
}

public struct ReaderToggleRow: View {
    private let title: String
    private let detail: String?
    @Binding private var isOn: Bool
    @Environment(\.readerTheme) private var theme

    public init(_ title: String, detail: String? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.detail = detail
        _isOn = isOn
    }

    public var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let detail { Text(detail).font(.footnote).foregroundStyle(theme.secondaryText) }
            }
        }
        .frame(maxWidth: .infinity, minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget),
               alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityValue(isOn ? "已开启" : "已关闭")
    }
}

public struct ReaderSegmentedControl<Selection: Hashable>: View {
    private let options: [Selection]
    private let title: (Selection) -> String
    @Binding private var selection: Selection
    @Environment(\.readerTheme) private var theme

    public init(options: [Selection], selection: Binding<Selection>, title: @escaping (Selection) -> String) {
        self.options = options
        _selection = selection
        self.title = title
    }

    public var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.self) { option in
                Button { selection = option } label: {
                    Text(title(option))
                        .frame(minWidth: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                               maxWidth: .infinity,
                               minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(selection == option ? theme.onAccent : theme.primaryText)
                .background(selection == option ? theme.accentFill : .clear, in: Capsule())
                .accessibilityAddTraits(selection == option ? .isSelected : [])
            }
        }
        .padding(4)
        .background(theme.segmentTrack, in: RoundedRectangle(cornerRadius: CGFloat(ReaderDesignMetrics.segmentedTrackRadius)))
        .overlay(RoundedRectangle(cornerRadius: CGFloat(ReaderDesignMetrics.segmentedTrackRadius)).stroke(theme.segmentTrackBorder, lineWidth: 1))
    }
}

public struct ReaderChoiceRow: View {
    private let title: String
    private let detail: String?
    private let selected: Bool
    private let action: () -> Void
    @Environment(\.readerTheme) private var theme

    public init(_ title: String, detail: String? = nil, selected: Bool, action: @escaping () -> Void) {
        self.title = title
        self.detail = detail
        self.selected = selected
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                    if let detail { Text(detail).font(.footnote).foregroundStyle(theme.secondaryText) }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
        }
        .buttonStyle(.plain)
        .foregroundStyle(selected ? theme.accent : theme.primaryText)
        .contentShape(Rectangle())
    }
}

public struct ReaderTopBar<Leading: View, Trailing: View>: View {
    private let title: String
    private let leading: Leading
    private let trailing: Trailing

    public init(_ title: String, @ViewBuilder leading: () -> Leading,
                @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.leading = leading()
        self.trailing = trailing()
    }

    public var body: some View {
        HStack(spacing: 12) {
            leading
            Text(title).font(.headline).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
        .frame(minHeight: 52)
        .padding(.horizontal, CGFloat(ReaderDesignMetrics.screenInset))
    }
}

public struct ReaderFloatingBottomBar<Content: View>: View {
    private let content: Content
    @Environment(\.readerTheme) private var theme

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        content
            .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(theme.elevated.opacity(0.96), in: Capsule())
            .overlay(Capsule().stroke(theme.outline, lineWidth: 1))
            .shadow(color: theme.shadow.opacity(0.18), radius: 12, y: 3)
            .padding(.horizontal, CGFloat(ReaderDesignMetrics.screenInset))
    }
}

public struct ReaderSheetShell<Content: View>: View {
    private let title: String?
    private let content: Content

    public init(title: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.spaceMedium)) {
            if let title { Text(title).font(.headline) }
            content
        }
        .padding(CGFloat(ReaderDesignMetrics.spaceMedium))
        .presentationDragIndicator(.visible)
    }
}

public struct ReaderDialogShell<Content: View>: View {
    private let title: String
    private let message: String?
    private let content: Content
    @Environment(\.readerTheme) private var theme

    public init(title: String, message: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.message = message
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            if let message { Text(message).foregroundStyle(theme.secondaryText) }
            content
        }
        .padding(CGFloat(ReaderDesignMetrics.spaceLarge))
    }
}

public struct ReaderNoCover: View {
    private let title: String
    @Environment(\.readerTheme) private var theme

    public init(title: String = "无封面") { self.title = title }

    public var body: some View {
        ZStack {
            theme.coverPlaceholder
            Image(systemName: "book.closed").font(.title2)
        }
        .foregroundStyle(theme.secondaryText)
        .accessibilityLabel(title)
    }
}

public struct ReaderBookRow<Cover: View>: View {
    private let title: String
    private let author: String?
    private let progress: Double?
    private let cover: Cover
    @Environment(\.readerTheme) private var theme

    public init(title: String, author: String? = nil, progress: Double? = nil,
                @ViewBuilder cover: () -> Cover) {
        self.title = title
        self.author = author
        self.progress = progress
        self.cover = cover()
    }

    public var body: some View {
        HStack(spacing: 12) {
            cover.frame(width: CGFloat(ReaderDesignMetrics.shelfCoverWidth), height: CGFloat(ReaderDesignMetrics.shelfCoverHeight))
                .clipShape(RoundedRectangle(cornerRadius: CGFloat(ReaderDesignMetrics.bookRowCoverRadius)))
            VStack(alignment: .leading, spacing: 4) {
                Text(title).lineLimit(ReaderDesignMetrics.shelfTitleMaxLines)
                if let author { Text(author).font(.footnote).foregroundStyle(theme.secondaryText).lineLimit(1) }
                if let progress { ProgressView(value: min(max(progress, 0), 1)).tint(theme.accent) }
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
        .contentShape(Rectangle())
    }
}

public struct ReaderAdaptiveShell<Sidebar: View, Content: View>: View {
    private let sidebar: Sidebar
    private let content: Content
    private let sidebarWidth: CGFloat

    public init(sidebarWidth: CGFloat = 240, @ViewBuilder sidebar: () -> Sidebar,
                @ViewBuilder content: () -> Content) {
        self.sidebar = sidebar()
        self.content = content()
        self.sidebarWidth = sidebarWidth
    }

    public var body: some View {
        GeometryReader { geometry in
            if geometry.size.width >= CGFloat(ReaderDesignMetrics.wideBreakpoint) {
                HStack(spacing: 0) {
                    sidebar.frame(width: sidebarWidth)
                    content.frame(maxWidth: .infinity)
                }
            } else {
                content
            }
        }
    }
}

public struct ReaderPageScaffold<Content: View, Overlay: View>: View {
    private let title: String
    private let content: Content
    private let boundedOverlay: Overlay
    private let overlayState: ReaderOverlayState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(_ title: String, overlayState: ReaderOverlayState = .hidden,
                @ViewBuilder content: () -> Content,
                @ViewBuilder boundedOverlay: () -> Overlay) {
        self.title = title
        self.content = content()
        self.boundedOverlay = boundedOverlay()
        self.overlayState = overlayState
    }

    public init(_ title: String, @ViewBuilder content: () -> Content)
    where Overlay == EmptyView {
        self.init(title, overlayState: .hidden, content: content, boundedOverlay: { EmptyView() })
    }

    public var body: some View {
        page
            .overlay(alignment: .top) {
                if overlayState.showsPassiveOverlay {
                    boundedOverlay
                        .frame(maxWidth: .infinity, alignment: .top)
                        .clipped()
                        .accessibilityElement(children: .contain)
                        .transition(.opacity)
                }
            }
            .clipped()
            .animation(ReaderMotion.overlayAnimation(reduceMotion: reduceMotion), value: overlayState)
    }

    private var page: some View {
        VStack(spacing: 0) {
            if !title.isEmpty {
                ReaderTopBar(title, leading: { EmptyView() }, trailing: { EmptyView() })
            }
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
