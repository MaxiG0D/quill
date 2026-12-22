import SwiftUI

/// The trailing end of a row's first line: star, snooze clock and time.
struct ThreadStatus: View {
    @Environment(MailStore.self) private var store
    @Environment(\.rowInk) private var ink

    let thread: MailThread

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.xxs + 2) {
            if thread.isStarred {
                Image(systemName: "star.fill")
                    .font(.caption)
                    .foregroundStyle(ink.warm)
                    .transition(PopTransition())
                    .accessibilityLabel("Starred")
            }
            if thread.isSnoozed(at: store.now), let wake = thread.snoozedUntil {
                Image(systemName: "clock.fill")
                    .font(.caption)
                    .foregroundStyle(ink.accent)
                    .accessibilityHidden(true)
                Text(EventDateText.short(wake, now: store.now, calendar: store.calendar))
                    .textRole(.meta)
                    .fontWeight(.semibold)
                    .foregroundStyle(ink.accent)
                    .accessibilityLabel("Snoozed until \(EventDateText.short(wake, now: store.now, calendar: store.calendar))")
            } else {
                if thread.hasReturned(at: store.now) {
                    Image(systemName: "clock")
                        .font(.caption)
                        .foregroundStyle(ink.secondary)
                        .accessibilityLabel("Back from snooze")
                }
                Text(store.timestamp.short(thread.date))
                    .textRole(.meta)
                    .fontWeight(thread.isUnread ? .semibold : .regular)
                    .foregroundStyle(thread.isUnread ? ink.accent : ink.secondary)
            }
        }
        .animation(Motion.pop, value: thread.isStarred)
        .starBurst(when: thread.isStarred, color: ink.warm)
    }
}
