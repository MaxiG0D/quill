import SwiftUI

/// Gmail's inbox tabs as a row of capsules under the Inbox title. Absent when the
/// account does not sort its mail into tabs.
struct CategoryTabs: View {
    @Environment(MailStore.self) private var store
    @Namespace private var pill

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.xs) {
                ForEach(store.inboxCategories) { category in
                    let isOn = store.category == category
                    Button {
                        withAnimation(Motion.land) { store.show(category) }
                    } label: {
                        Text(category.title)
                            .textRole(.chip)
                            .foregroundStyle(isOn ? Palette.onFill : Palette.label)
                            .padding(.horizontal, Spacing.s)
                            .padding(.vertical, Spacing.xxs + 2)
                            .background {
                                // One pill that slides from tab to tab.
                                if isOn {
                                    Capsule()
                                        .fill(Palette.accentFill)
                                        .matchedGeometryEffect(id: "pill", in: pill)
                                }
                            }
                            .background(Palette.surface, in: .capsule)
                            .contentShape(.capsule)
                    }
                    .buttonStyle(.pressable)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
        }
        .scrollClipDisabled()
    }
}
