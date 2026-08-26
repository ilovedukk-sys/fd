import UIKit

final class TrackpadViewController: UIViewController {

    private let session = AppSession.shared

    private let padView = UIView()
    private let hintLabel = UILabel()
    private let statusLabel = UILabel()

    private var pendingDx: Double = 0
    private var pendingDy: Double = 0
    private var flushTimer: Timer?
    private let moveScale: Double = 1.6
    private let scrollScale: Double = 0.5

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.bg
        title = "Трекпад"
        buildLayout()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        openPointer()
        startFlushTimer()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        flushTimer?.invalidate()
        flushTimer = nil
    }

    private func buildLayout() {
        padView.backgroundColor = Theme.card
        padView.layer.cornerRadius = 20
        padView.isUserInteractionEnabled = true
        view.addSubview(padView)

        hintLabel.text = "Проведите пальцем — курсор\nТап — клик · Два пальца — прокрутка\nДвойной тап — Назад"
        hintLabel.textColor = Theme.secondaryText
        hintLabel.font = .systemFont(ofSize: 14)
        hintLabel.textAlignment = .center
        hintLabel.numberOfLines = 0
        padView.addSubview(hintLabel)

        statusLabel.text = ""
        statusLabel.textColor = Theme.secondaryText
        statusLabel.font = .systemFont(ofSize: 12)
        statusLabel.textAlignment = .center
        view.addSubview(statusLabel)

        let back = ActionButton(title: "◀︎ Назад", fontSize: 16)
        back.handler = { [weak self] in self?.pressButton("BACK") }
        let home = ActionButton(title: "Домой", fontSize: 16)
        home.handler = { [weak self] in self?.pressButton("HOME") }
        let click = ActionButton(title: "OK (клик)", backgroundColor: Theme.okGreen, fontSize: 16)
        click.handler = { [weak self] in self?.click() }

        let buttonsRow = UIStackView(arrangedSubviews: [back, home, click])
        buttonsRow.axis = .horizontal
        buttonsRow.distribution = .fillEqually
        buttonsRow.spacing = 10

        buttonsRow.translatesAutoresizingMaskIntoConstraints = false
        [padView, statusLabel, buttonsRow].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
        }

        NSLayoutConstraint.activate([
            padView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            padView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            padView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            padView.bottomAnchor.constraint(equalTo: statusLabel.topAnchor, constant: -8),

            hintLabel.centerXAnchor.constraint(equalTo: padView.centerXAnchor),
            hintLabel.centerYAnchor.constraint(equalTo: padView.centerYAnchor),

            statusLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            statusLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            statusLabel.bottomAnchor.constraint(equalTo: buttonsRow.topAnchor, constant: -8),
            statusLabel.heightAnchor.constraint(equalToConstant: 18),

            buttonsRow.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            buttonsRow.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            buttonsRow.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),
            buttonsRow.heightAnchor.constraint(equalToConstant: 48)
        ])

        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.maximumNumberOfTouches = 2
        pan.minimumNumberOfTouches = 1
        padView.addGestureRecognizer(pan)

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap))
        padView.addGestureRecognizer(tap)

        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap))
        doubleTap.numberOfTapsRequired = 2
        padView.addGestureRecognizer(doubleTap)
        tap.require(toFail: doubleTap)
    }

    // MARK: - Gestures

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        guard gesture.state == .changed else { return }
        let translation = gesture.translation(in: padView)
        if gesture.numberOfTouches == 2 {
            pendingDx += Double(-translation.x) * scrollScale
            pendingDy += Double(-translation.y) * scrollScale
        } else {
            pendingDx += Double(translation.x) * moveScale
            pendingDy += Double(translation.y) * moveScale
        }
        gesture.setTranslation(.zero, in: padView)
    }

    @objc private func handleTap() {
        Haptics.tap()
        click()
    }

    @objc private func handleDoubleTap() {
        Haptics.heavy()
        pressButton("BACK")
    }

    // MARK: - Pointer transport

    private func flushAccumulated() {
        guard pendingDx != 0 || pendingDy != 0 else { return }
        guard let socket = session.pointerForCurrentHost(), socket.isOpen else { return }
        let dx = pendingDx.rounded()
        let dy = pendingDy.rounded()
        pendingDx -= dx
        pendingDy -= dy
        socket.move(dx: dx, dy: dy)
    }

    private func startFlushTimer() {
        flushTimer?.invalidate()
        flushTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            self?.flushAccumulated()
        }
    }

    private func ensureSocket(completion: @escaping (PointerSocket?) -> Void) {
        guard let socket = session.pointerForCurrentHost() else {
            statusLabel.text = "Нет активного подключения к ТВ"
            completion(nil)
            return
        }
        if socket.isOpen {
            completion(socket)
            return
        }
        statusLabel.text = "Подключение курсора…"
        socket.open { [weak self] opened in
            self?.statusLabel.text = opened ? nil : "Не удалось открыть курсор"
            completion(opened ? socket : nil)
        }
    }

    private func click() {
        ensureSocket { socket in
            socket?.click()
        }
    }

    private func pressButton(_ name: String) {
        ensureSocket { socket in
            socket?.pressButton(name)
        }
    }

    private func openPointer() {
        ensureSocket { _ in }
    }
}
