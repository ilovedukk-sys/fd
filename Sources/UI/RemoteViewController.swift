import UIKit

final class RemoteViewController: UIViewController {

    private let session = AppSession.shared
    private let client = AppSession.shared.client

    private let statusLabel = UILabel()
    private let volumeLabel = UILabel()
    private var isMuted = false
    private var isPlaying = false

    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.bg
        title = "Пульт"
        buildHeader()
        buildContent()
        refreshStatus()
        NotificationCenter.default.addObserver(self,
                                               selector: #selector(appDidBecomeActive),
                                               name: UIApplication.didBecomeActiveNotification,
                                               object: nil)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refreshStatus()
    }

    @objc private func appDidBecomeActive() {
        refreshStatus()
    }

    // MARK: - Layout

    private func buildHeader() {
        statusLabel.textColor = Theme.secondaryText
        statusLabel.font = .systemFont(ofSize: 12)
        statusLabel.textAlignment = .center
        navigationItem.titleView = statusLabel

        let powerItem = UIBarButtonItem(title: "⏻ Выкл",
                                        style: .plain,
                                        target: self,
                                        action: #selector(powerTapped))
        powerItem.tintColor = Theme.accent
        navigationItem.rightBarButtonItem = powerItem

        let keyboardItem = UIBarButtonItem(title: "⌨ Клавиатура",
                                           style: .plain,
                                           target: self,
                                           action: #selector(keyboardTapped))
        keyboardItem.tintColor = Theme.text
        navigationItem.leftBarButtonItem = keyboardItem
    }

    private func buildContent() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        view.addSubview(scrollView)

        contentStack.axis = .vertical
        contentStack.spacing = 22
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.topAnchor, constant: 16),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -24),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor, constant: 20),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor, constant: -20),
            contentStack.widthAnchor.constraint(equalTo: scrollView.widthAnchor, constant: -40)
        ])

        contentStack.addArrangedSubview(makeVolumeRow())
        contentStack.addArrangedSubview(makeDPad())
        contentStack.addArrangedSubview(makeChannelRow())
        contentStack.addArrangedSubview(makeMediaRow())
    }

    private func makeSquareButton(title: String,
                                  backgroundColor: UIColor = Theme.card,
                                  fontSize: CGFloat = 26) -> HoldRepeatButton {
        HoldRepeatButton(title: title, backgroundColor: backgroundColor, fontSize: fontSize, cornerRadius: 14)
    }

    private func makeVolumeRow() -> UIStackView {
        volumeLabel.text = "–"
        volumeLabel.font = .monospacedDigitSystemFont(ofSize: 30, weight: .bold)
        volumeLabel.textColor = Theme.text
        volumeLabel.textAlignment = .center

        let down = makeSquareButton(title: "−")
        down.handler = { [weak self] in self?.client.volumeDown(); self?.refreshVolumeSoon() }

        let up = makeSquareButton(title: "+")
        up.handler = { [weak self] in self?.client.volumeUp(); self?.refreshVolumeSoon() }

        let mute = ActionButton(title: "🔇", fontSize: 24)
        mute.handler = { [weak self] in
            guard let self = self else { return }
            self.isMuted.toggle()
            self.client.setMuted(self.isMuted)
        }

        let row = UIStackView(arrangedSubviews: [down, mute, volumeLabel, up])
        row.axis = .horizontal
        row.distribution = .fillEqually
        row.alignment = .center
        row.spacing = 12
        volumeLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        row.heightAnchor.constraint(equalToConstant: 76).isActive = true
        return row
    }

    private func makeDPad() -> UIView {
        let ok = ActionButton(title: "OK", backgroundColor: Theme.okGreen, fontSize: 22)
        ok.handler = { [weak self] in self?.pointerClick() }

        let up = makeSquareButton(title: "▲")
        up.handler = { [weak self] in self?.pressPointerButton("UP") }
        let down = makeSquareButton(title: "▼")
        down.handler = { [weak self] in self?.pressPointerButton("DOWN") }
        let left = makeSquareButton(title: "◀︎")
        left.handler = { [weak self] in self?.pressPointerButton("LEFT") }
        let right = makeSquareButton(title: "▶︎")
        right.handler = { [weak self] in self?.pressPointerButton("RIGHT") }

        let back = ActionButton(title: "◀︎ Назад", fontSize: 15)
        back.handler = { [weak self] in self?.pressPointerButton("BACK") }
        let home = ActionButton(title: "Домой", fontSize: 15)
        home.handler = { [weak self] in self?.pressPointerButton("HOME") }

        let row1 = UIStackView(arrangedSubviews: [spacer(), up, spacer()])
        let row2 = UIStackView(arrangedSubviews: [left, ok, right])
        let row3 = UIStackView(arrangedSubviews: [back, down, home])

        for row in [row1, row2, row3] {
            row.axis = .horizontal
            row.distribution = .fillEqually
            row.spacing = 10
            row.heightAnchor.constraint(equalToConstant: 64).isActive = true
        }

        let grid = UIStackView(arrangedSubviews: [row1, row2, row3])
        grid.axis = .vertical
        grid.distribution = .fillEqually
        grid.spacing = 10
        return grid
    }

    private func spacer() -> UIView {
        let view = UIView()
        view.isHidden = true
        return view
    }

    private func makeChannelRow() -> UIStackView {
        let down = makeSquareButton(title: "CH −", fontSize: 18)
        down.handler = { [weak self] in self?.client.channelDown() }

        let up = makeSquareButton(title: "CH +", fontSize: 18)
        up.handler = { [weak self] in self?.client.channelUp() }

        let number = ActionButton(title: "# Канал", fontSize: 16)
        number.handler = { [weak self] in self?.enterChannelNumber() }

        let row = UIStackView(arrangedSubviews: [down, number, up])
        row.axis = .horizontal
        row.distribution = .fillEqually
        row.spacing = 12
        row.heightAnchor.constraint(equalToConstant: 60).isActive = true
        return row
    }

    private func makeMediaRow() -> UIStackView {
        let rewind = ActionButton(title: "⏪", fontSize: 24)
        rewind.handler = { [weak self] in self?.client.rewind() }

        let playPause = ActionButton(title: "▶︎ / ⏸", fontSize: 20, cornerRadius: 30)
        playPause.handler = { [weak self] in
            guard let self = self else { return }
            if self.isPlaying {
                self.client.pause()
            } else {
                self.client.play()
            }
            self.isPlaying.toggle()
        }

        let forward = ActionButton(title: "⏩", fontSize: 24)
        forward.handler = { [weak self] in self?.client.fastForward() }

        let stop = ActionButton(title: "⏹", fontSize: 24)
        stop.handler = { [weak self] in
            self?.client.stopMedia()
            self?.isPlaying = false
        }

        let row = UIStackView(arrangedSubviews: [rewind, playPause, forward, stop])
        row.axis = .horizontal
        row.distribution = .fillEqually
        row.spacing = 12
        row.heightAnchor.constraint(equalToConstant: 60).isActive = true
        return row
    }

    // MARK: - Actions

    @objc private func powerTapped() {
        let alert = UIAlertController(title: "Выключить телевизор?",
                                      message: nil,
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Выключить", style: .destructive) { [weak self] _ in
            self?.client.powerOff()
        })
        alert.addAction(UIAlertAction(title: "Отмена", style: .cancel))
        present(alert, animated: true)
    }

    @objc private func keyboardTapped() {
        let overlay = KeyboardOverlayController()
        overlay.modalPresentationStyle = .overFullScreen
        present(overlay, animated: true)
    }

    private func enterChannelNumber() {
        let alert = UIAlertController(title: "Номер канала",
                                      message: nil,
                                      preferredStyle: .alert)
        alert.addTextField { field in
            field.keyboardType = .numberPad
            field.placeholder = "Например 5"
        }
        alert.addAction(UIAlertAction(title: "Включить", style: .default) { [weak self] _ in
            guard let text = alert.textFields?.first?.text,
                  !text.isEmpty else { return }
            self?.client.openChannel(number: text)
        })
        alert.addAction(UIAlertAction(title: "Отмена", style: .cancel))
        present(alert, animated: true)
    }

    // MARK: - Pointer helpers

    private func pointerSocket() -> PointerSocket? {
        return session.pointerForCurrentHost()
    }

    private func pressPointerButton(_ name: String) {
        guard client.isConnected else {
            showToastLocal("Нет подключения к ТВ")
            return
        }
        guard let socket = pointerSocket() else { return }
        socket.open { [weak self] opened in
            if opened {
                socket.pressButton(name)
            } else {
                self?.showToastLocal("Кнопка недоступна на этой модели ТВ")
            }
        }
    }

    private func pointerClick() {
        Haptics.heavy()
        guard let socket = pointerSocket() else { return }
        socket.open { opened in
            if opened {
                socket.click()
            }
        }
    }

    // MARK: - Status

    private func refreshStatus() {
        guard client.isConnected else {
            statusLabel.text = client.host.map { "Нет связи с \($0)" } ?? "Нет подключения"
            volumeLabel.text = "–"
            return
        }
        statusLabel.text = "Подключено: \(client.host ?? "")"
        refreshVolume()
    }

    private func refreshVolume() {
        client.volumeStatus { [weak self] result in
            guard let self = self else { return }
            if case .success(let status) = result {
                self.volumeLabel.text = "\(status.volume)"
                self.isMuted = status.muted
                self.volumeLabel.textColor = status.muted ? Theme.secondaryText : Theme.text
            }
        }
    }

    private func refreshVolumeSoon() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            self?.refreshVolume()
        }
    }

    private func showToastLocal(_ text: String) {
        let alert = UIAlertController(title: nil, message: text, preferredStyle: .alert)
        present(alert, animated: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak alert] in
            alert?.dismiss(animated: false)
        }
    }
}
