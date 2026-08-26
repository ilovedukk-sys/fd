import UIKit

enum Theme {
    static let bg = UIColor(red: 0.07, green: 0.08, blue: 0.10, alpha: 1)
    static let card = UIColor(red: 0.13, green: 0.14, blue: 0.17, alpha: 1)
    static let cardPressed = UIColor(red: 0.22, green: 0.24, blue: 0.28, alpha: 1)
    static let accent = UIColor(red: 0.85, green: 0.20, blue: 0.25, alpha: 1)
    static let okGreen = UIColor(red: 0.16, green: 0.55, blue: 0.32, alpha: 1)
    static let text = UIColor.white
    static let secondaryText = UIColor(white: 0.65, alpha: 1)
}

enum Haptics {
    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func heavy() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

class ActionButton: UIButton {

    var handler: (() -> Void)?

    private let normalColor: UIColor

    init(title: String,
         backgroundColor: UIColor = Theme.card,
         titleColor: UIColor = Theme.text,
         fontSize: CGFloat = 18,
         cornerRadius: CGFloat = 14) {
        self.normalColor = backgroundColor
        super.init(frame: .zero)
        setTitle(title, for: .normal)
        setTitleColor(titleColor, for: .normal)
        self.backgroundColor = backgroundColor
        titleLabel?.font = .boldSystemFont(ofSize: fontSize)
        layer.cornerRadius = cornerRadius
        translatesAutoresizingMaskIntoConstraints = false
        addTarget(self, action: #selector(touchDownInside), for: .touchDown)
        addTarget(self, action: #selector(touchUpInsideInternal), for: .touchUpInside)
        addTarget(self, action: #selector(touchEndedOutside), for: [.touchUpOutside, .touchCancel])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    @objc private func touchDownInside() {
        backgroundColor = Theme.cardPressed
        pressBegan()
    }

    @objc private func touchUpInsideInternal() {
        backgroundColor = normalColor
        pressEnded()
        performAction()
    }

    @objc private func touchEndedOutside() {
        backgroundColor = normalColor
        pressEnded()
    }

    func pressBegan() {}

    func pressEnded() {}

    func performAction() {
        Haptics.tap()
        handler?()
    }
}

final class HoldRepeatButton: ActionButton {

    var repeatDelay: TimeInterval = 0.45
    var repeatInterval: TimeInterval = 0.12

    private var delayTimer: Timer?
    private var repeatTimer: Timer?
    private var pressIsActive = false

    override func pressBegan() {
        pressIsActive = true
        performAction()
        let delayTimer = Timer.scheduledTimer(withTimeInterval: repeatDelay, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            self.repeatTimer = Timer.scheduledTimer(withTimeInterval: self.repeatInterval, repeats: true, block: { [weak self] _ in
                self?.performAction()
            })
        }
        self.delayTimer = delayTimer
    }

    override func pressEnded() {
        pressIsActive = false
        stopTimers()
    }

    override func performAction() {
        guard pressIsActive else { return }
        Haptics.tap()
        handler?()
    }

    private func stopTimers() {
        delayTimer?.invalidate()
        repeatTimer?.invalidate()
        delayTimer = nil
        repeatTimer = nil
    }

    deinit {
        stopTimers()
    }
}

extension UIView {
    func pin(to parent: UIView, insets: UIEdgeInsets = .zero) {
        translatesAutoresizingMaskIntoConstraints = false
        parent.addSubview(self)
        NSLayoutConstraint.activate([
            leadingAnchor.constraint(equalTo: parent.leadingAnchor, constant: insets.left),
            trailingAnchor.constraint(equalTo: parent.trailingAnchor, constant: -insets.right),
            topAnchor.constraint(equalTo: parent.topAnchor, constant: insets.top),
            bottomAnchor.constraint(equalTo: parent.bottomAnchor, constant: -insets.bottom)
        ])
    }
}
