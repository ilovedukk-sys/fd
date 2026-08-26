import UIKit

final class KeyboardOverlayController: UIViewController {

    private let session = AppSession.shared

    private let textField = UITextField()
    private let statusLabel = UILabel()
    private let dimmingView = UIView()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(white: 0, alpha: 0.55)

        let panel = UIView()
        panel.backgroundColor = Theme.bg
        panel.layer.cornerRadius = 18
        view.addSubview(panel)
        self.panel = panel

        statusLabel.text = "Активация клавиатуры…"
        statusLabel.font = .systemFont(ofSize: 12)
        statusLabel.textColor = Theme.secondaryText
        statusLabel.textAlignment = .center

        textField.backgroundColor = Theme.card
        textField.textColor = Theme.text
        textField.font = .systemFont(ofSize: 20)
        textField.layer.cornerRadius = 12
        textField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 1))
        textField.leftViewMode = .always
        textField.autocorrectionType = .no
        textField.becomeFirstResponder()
        textField.addTarget(self, action: #selector(textChanged), for: .editingChanged)

        let enter = ActionButton(title: "Enter ⏎", backgroundColor: Theme.okGreen, fontSize: 17)
        enter.handler = { [weak self] in
            Haptics.heavy()
            session.keyboard.sendButton("ENTER")
        }

        let backspace = ActionButton(title: "⌫", fontSize: 20)
        backspace.handler = { [weak self] in
            session.keyboard.sendButton("DELETE")
        }

        let clear = ActionButton(title: "Очистить", fontSize: 15)
        clear.handler = { [weak self] in
            self?.textField.text = ""
            session.keyboard.send(text: "")
        }

        let buttonsRow = UIStackView(arrangedSubviews: [enter, backspace, clear])
        buttonsRow.axis = .horizontal
        buttonsRow.distribution = .fillEqually
        buttonsRow.spacing = 10

        let closeButton = UIButton(type: .system)
        closeButton.setTitle("✕ Закрыть", for: .normal)
        closeButton.tintColor = Theme.secondaryText
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)

        [statusLabel, textField, buttonsRow, closeButton].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            panel.addSubview($0)
        }

        NSLayoutConstraint.activate([
            panel.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            panel.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            panel.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            closeButton.topAnchor.constraint(equalTo: panel.topAnchor, constant: 10),
            closeButton.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -16),

            statusLabel.topAnchor.constraint(equalTo: panel.topAnchor, constant: 14),
            statusLabel.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 20),

            textField.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 12),
            textField.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 20),
            textField.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -20),
            textField.heightAnchor.constraint(equalToConstant: 52),

            buttonsRow.topAnchor.constraint(equalTo: textField.bottomAnchor, constant: 12),
            buttonsRow.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 20),
            buttonsRow.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -20),
            buttonsRow.heightAnchor.constraint(equalToConstant: 46),

            buttonsRow.bottomAnchor.constraint(equalTo: panel.safeAreaLayoutGuide.bottomAnchor, constant: -14)
        ])

        activateKeyboard()
    }

    private var panel: UIView!

    @objc private func textChanged() {
        session.keyboard.send(text: textField.text ?? "")
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }

    private func activateKeyboard() {
        session.keyboard.activate { [weak self] success in
            guard let self = self else { return }
            if success {
                self.statusLabel.text = "Введите текст — он появится на ТВ"
                self.statusLabel.textColor = Theme.okGreen
            } else {
                self.statusLabel.text = "Не удалось активировать клавиатуру"
                self.statusLabel.textColor = Theme.accent
            }
        }
    }
}
