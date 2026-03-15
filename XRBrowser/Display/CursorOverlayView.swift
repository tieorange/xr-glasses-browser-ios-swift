import UIKit

final class CursorOverlayView: UIView {

    private let cursorLayer = CAShapeLayer()
    private let cursorRadius: CGFloat = 6

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        isUserInteractionEnabled = false
        backgroundColor = .clear

        let path = UIBezierPath(
            ovalIn: CGRect(x: -cursorRadius, y: -cursorRadius,
                           width: cursorRadius * 2, height: cursorRadius * 2)
        )
        cursorLayer.path = path.cgPath
        cursorLayer.fillColor = UIColor.white.cgColor
        cursorLayer.strokeColor = UIColor.black.withAlphaComponent(0.8).cgColor
        cursorLayer.lineWidth = 1.5
        cursorLayer.shadowColor = UIColor.black.cgColor
        cursorLayer.shadowOpacity = 0.4
        cursorLayer.shadowRadius = 3
        cursorLayer.shadowOffset = CGSize(width: 0, height: 1)
        cursorLayer.position = CGPoint(x: -100, y: -100)

        layer.addSublayer(cursorLayer)
    }

    @MainActor
    func moveCursor(to point: CGPoint) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        cursorLayer.position = point
        CATransaction.commit()
    }
}
