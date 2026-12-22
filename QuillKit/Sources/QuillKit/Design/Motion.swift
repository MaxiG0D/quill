import SwiftUI

/// The animation curves used across the app, so motion feels like one hand made it.
enum Motion {
    /// Rows leaving and arriving, selection changes.
    static let list = Animation.snappy(duration: 0.23)
    /// Cards opening and closing.
    static let expand = Animation.spring(duration: 0.28, bounce: 0.16)
    /// Small state flips such as a chip.
    static let quick = Animation.snappy(duration: 0.15)
    /// Larger scene changes such as entering search.
    static let scene = Animation.smooth(duration: 0.26)
    /// Things that land: notices, tabs, a pinned email reaching the top.
    static let land = Animation.spring(duration: 0.32, bounce: 0.22)
    /// Small marks that pop: the star and the unread mark.
    static let pop = Animation.spring(duration: 0.34, bounce: 0.5)
}
