/// Whether the Pro features (recording, instant replay, looks and console profiles) may be used.
public enum ProAccess: Equatable, Sendable {
    /// Pro is not on sale yet: everything works, labelled as a preview.
    case preview
    /// On sale, and this computer has no active license. What was saved stays saved, and comes back with Pro.
    case locked
    case unlocked

    public var isAllowed: Bool { self != .locked }
}

extension PictureSetup {
    /// The part of the setup that may be shown: the look is Pro; shape, colors and sound delay are always free.
    public func allowed(by access: ProAccess) -> PictureSetup {
        var setup = self
        if !access.isAllowed { setup.look = .none }
        return setup
    }
}
