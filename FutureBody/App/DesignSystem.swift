import SwiftUI
import UIKit

enum AppColor {
    static let buttonFill = Color(red: 0.13, green: 0.36, blue: 0.32)
    static let accent = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.56, green: 0.88, blue: 0.80, alpha: 1)
            : UIColor(red: 0.13, green: 0.36, blue: 0.32, alpha: 1)
    })
    static let caption = Color(uiColor: UIColor { traits in
        if traits.accessibilityContrast == .high { return UIColor.label.resolvedColor(with: traits) }
        return traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.74, green: 0.78, blue: 0.78, alpha: 1)
            : UIColor(red: 0.31, green: 0.36, blue: 0.36, alpha: 1)
    })
    static let accentSoft = accent.opacity(0.12)
    static let warm = Color.orange
    static let positive = Color(red: 0.18, green: 0.55, blue: 0.38)
}

enum AppFont {
    // Navigation and tab titles are drawn by UIKit outside the SwiftUI font environment.
    @MainActor
    static func configureControls() {
        func attributes(_ size: CGFloat, _ style: UIFont.TextStyle) -> [NSAttributedString.Key: Any] {
            guard let face = UIFont(name: "LINESeedJPApp_TTF-Bold", size: size) else {
                assertionFailure("Missing bundled LINE Seed JP Bold")
                return [:]
            }
            return [.font: UIFontMetrics(forTextStyle: style).scaledFont(for: face)]
        }

        let navigation = UINavigationBar.appearance()
        navigation.titleTextAttributes = attributes(17, .headline)
        navigation.largeTitleTextAttributes = attributes(34, .largeTitle)
        let barButtons = UIBarButtonItem.appearance()
        let tabs = UITabBarItem.appearance()
        let segments = UISegmentedControl.appearance()
        barButtons.setTitleTextAttributes(attributes(16, .body), for: .normal)
        for state: UIControl.State in [.normal, .selected] {
            tabs.setTitleTextAttributes(attributes(10, .caption2), for: state)
            segments.setTitleTextAttributes(attributes(13, .footnote), for: state)
        }
    }

    static func regular(_ size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("LINESeedJPApp_TTF-Regular", size: size, relativeTo: style)
    }

    static func bold(_ size: CGFloat, relativeTo style: Font.TextStyle = .headline) -> Font {
        .custom("LINESeedJPApp_TTF-Bold", size: size, relativeTo: style)
    }

    static func extraBold(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> Font {
        .custom("LINESeedJPApp_TTF-ExtraBold", size: size, relativeTo: style)
    }
}

struct CardSurface: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(18)
            .background(Color(uiColor: .secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

extension View {
    func cardSurface() -> some View {
        modifier(CardSurface())
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppFont.bold(17, relativeTo: .body))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(AppColor.buttonFill.opacity(configuration.isPressed ? 0.78 : 1))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppFont.bold(16, relativeTo: .body))
            .foregroundStyle(AppColor.accent)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(AppColor.accentSoft.opacity(configuration.isPressed ? 0.7 : 1))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct SectionHeading: View {
    let title: String
    let subtitle: String?

    init(_ title: String, subtitle: String? = nil) {
        self.title = title
        self.subtitle = subtitle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(AppFont.bold(21, relativeTo: .title2))
                .foregroundStyle(.primary)

            if let subtitle {
                Text(subtitle)
                    .font(AppFont.regular(14, relativeTo: .subheadline))
                    .foregroundStyle(AppColor.caption)
            }
        }
    }
}
