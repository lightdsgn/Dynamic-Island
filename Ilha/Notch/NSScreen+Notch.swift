import AppKit

extension NSScreen {
    var hasNotch: Bool { safeAreaInsets.top > 0 }

    /// Retângulo do notch em coordenadas de tela. Em telas sem notch, simula um no topo.
    var notchRect: CGRect {
        if hasNotch, let left = auxiliaryTopLeftArea, let right = auxiliaryTopRightArea {
            let width = frame.width - left.width - right.width + 20
            let height = safeAreaInsets.top
            return CGRect(x: frame.midX - width / 2, y: frame.maxY - height, width: width, height: height)
        }
        let menuBar = max(frame.maxY - visibleFrame.maxY, 24)
        let width: CGFloat = 170
        return CGRect(x: frame.midX - width / 2, y: frame.maxY - menuBar, width: width, height: menuBar)
    }

    static var notchScreen: NSScreen? {
        screens.first(where: { $0.hasNotch }) ?? main
    }
}
