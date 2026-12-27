import CoreGraphics

/// Pure window-resize geometry for the panel.
enum PanelGeometry {
    /// AppKit window origin is the bottom-left corner, so keeping the top
    /// edge fixed while the height changes means moving the origin by the
    /// height delta — even after the user has dragged the panel.
    static func fixedTopOriginY(
        currentOriginY: CGFloat,
        currentHeight: CGFloat,
        newHeight: CGFloat
    ) -> CGFloat {
        currentOriginY + currentHeight - newHeight
    }
}