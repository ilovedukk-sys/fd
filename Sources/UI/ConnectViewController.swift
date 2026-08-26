import UIKit

final class ConnectViewController: UIViewController {

    private let session = AppSession.shared
    private let discovery = SSDPDiscovery()

    private var discovered: [DiscoveredTV] = []
    private var pairingAlert: UIAlertController?

    private let statusLabel = UILabel()
    private let activityIndicator = UIActivityIndicatorView(style: .whiteLarge)
    private let hostTextField = UITextField()
    private let connectButton = ActionButton(title: "Подключиться", backgroundColor: Theme.accent, cornerRadius: 12)
    private let scanButton = ActionButton(title: "Поиск телевизоров", backgroundColor: Theme.card, fontSize: 16, cornerRadius: 12)
    private let tableView = UITableView(frame: .zero, style: .plain)

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "LG Пульт"
        view.backgroundColor = Theme.bg
        navigationItem.backBarButtonItem = UIBarButtonItem(title: "", style: .plain, target: nil, action: nil)
        buildLayout()
        configureClient()
    }

    private func buildLayout() {
        statusLabel.textColor = Theme.secondaryText
        statusLabel.font = .systemFont(ofSize: 14)
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 2
        view.addSubview(statusLabel)

        activityIndicator.hidesWhenStopped = true
        view.addSubview(activityIndicator)

        hostTextField.placeholder = "IP-адрес ТВ (например 192.168.1.42)"
        hostTextField.keyboardType = .decimalPad
        hostTextField.backgroundColor = Theme.card
        hostTextField.textColor = Theme.text
        hostTextField.attributedPlaceholder = NSAttributedString(
            string: hostTextField.placeholder ?? "",
            attributes: [.foregroundColor: Theme.secondaryText]
        )
        hostTextField.layer.cornerRadius = 12
        hostTextField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 1))
        hostTextField.leftViewMode = .always
        hostTextField.autocorrectionType = .no
        hostTextField.autocapitalizationType = .none
        hostTextField.returnKeyType = .done
        view.addSubview(hostTextField)

        connectButton.handler = { [weak self] in
            self?.connectManually()
        }
        view.addSubview(connectButton)

        scanButton.handler = { [weak self] in
            self?.startScan()
        }
        view.addSubview(scanButton)

        tableView.backgroundColor = .clear
        tableView.delegate = self
        tableView.dataSource = self
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
        tableView.separatorColor = UIColor(white: 1, alpha: 0.08)
        view.addSubview(tableView)

        tableView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            hostTextField.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
            hostTextField.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            hostTextField.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            hostTextField.heightAnchor.constraint(equalToConstant: 48),

            connectButton.topAnchor.constraint(equalTo: hostTextField.bottomAnchor, constant: 12),
            connectButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            connectButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            connectButton.heightAnchor.constraint(equalToConstant: 48),

            scanButton.topAnchor.constraint(equalTo: connectButton.bottomAnchor, constant: 10),
            scanButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            scanButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            scanButton.heightAnchor.constraint(equalToConstant: 40),

            statusLabel.topAnchor.constraint(equalTo: scanButton.bottomAnchor, constant: 18),
            statusLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            statusLabel.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 20),

            activityIndicator.centerXAnchor.constraint(equalTo: statusLabel.centerXAnchor),
            activityIndicator.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 10),

            tableView.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 8),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    private func configureClient() {
        session.client.onStateChange = { [weak self] state in
            guard let self = self else { return }
            switch state {
            case .awaitingPairing:
                self.showPairingPrompt()
            case .connected:
                self.dismissPairingPrompt()
            case .disconnected(let message):
                self.dismissPairingPrompt()
                if !self.isViewVisibleInStack() { return }
                self.statusLabel.text = message
                self.activityIndicator.stopAnimating()
            default:
                break
            }
        }
    }

    private func isViewVisibleInStack() -> Bool {
        navigationController?.topViewController == self || navigationController?.viewControllers.first is UITabBarController
    }

    private func startScan() {
        view.endEditing(true)
        discovered = []
        tableView.reloadData()
        statusLabel.text = "Поиск телевизоров в сети…"
        activityIndicator.startAnimating()
        discovery.search(timeout: 6) { [weak self] tvs in
            guard let self = self else { return }
            self.activityIndicator.stopAnimating()
            self.discovered = tvs
            self.tableView.reloadData()
            self.statusLabel.text = tvs.isEmpty
                ? "Телевизоры не найдены. Введите IP вручную."
                : "Найдено: \(tvs.count). Нажмите на телевизор для подключения."
        }
    }

    private func connectManually() {
        view.endEditing(true)
        var host = hostTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if host.isEmpty {
            host = session.store.lastHost ?? ""
        }
        guard isValidHost(host) else {
            statusLabel.text = "Введите корректный IP-адрес"
            return
        }
        connect(host: host)
    }

    private func isValidHost(_ host: String) -> Bool {
        let parts = host.split(separator: ".")
        guard parts.count == 4 else { return false }
        return parts.allSatisfy {
            let value = Int($0)
            return value != nil && $0.allSatisfy { $0.isNumber } && (0...255).contains(value!)
        }
    }

    private func connect(host: String) {
        statusLabel.text = "Подключение к \(host)…"
        activityIndicator.startAnimating()
        let storedKey = session.store.clientKey(for: host)
        session.client.connect(host: host, storedClientKey: storedKey) { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .success(let clientKey):
                Haptics.success()
                self.session.store.save(clientKey: clientKey, for: host)
                self.session.store.remember(host: host)
                self.activityIndicator.stopAnimating()
                self.openMainTabs()
            case .failure(let error):
                self.activityIndicator.stopAnimating()
                self.statusLabel.text = error.localizedDescription
                self.presentError(error)
            }
        }
    }

    private func presentError(_ error: LGError) {
        let alert = UIAlertController(title: "Ошибка подключения",
                                      message: error.localizedDescription,
                                      preferredStyle: .alert)
        if let host = session.client.host, !session.store.clientKey(for: host).isEmpty {
            alert.addAction(UIAlertAction(title: "Сбросить сопряжение", style: .destructive) { [weak self] _ in
                guard let self = self, let host = self.session.client.host else { return }
                self.session.store.removePairing(for: host)
                self.connect(host: host)
            })
        }
        alert.addAction(UIAlertAction(title: "OK", style: .cancel))
        present(alert, animated: true)
    }

    private func showPairingPrompt() {
        guard pairingAlert == nil else { return }
        let alert = UIAlertController(title: "Требуется подтверждение",
                                      message: "Нажмите «Разрешить» / «ОК» на экране телевизора",
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Отмена", style: .cancel) { [weak self] _ in
            AppSession.shared.reset()
            self?.statusLabel.text = "Подключение отменено"
            self?.activityIndicator.stopAnimating()
        })
        pairingAlert = alert
        present(alert, animated: true)
    }

    private func dismissPairingPrompt() {
        pairingAlert?.dismiss(animated: true)
        pairingAlert = nil
    }

    private func openMainTabs() {
        let tabs = UITabBarController()
        tabs.tabBar.barStyle = .black

        let remote = RemoteViewController()
        remote.tabBarItem = UITabBarItem(title: "Пульт", image: nil, tag: 0)

        let trackpad = TrackpadViewController()
        trackpad.tabBarItem = UITabBarItem(title: "Трекпад", image: nil, tag: 1)

        let apps = AppsViewController()
        apps.tabBarItem = UITabBarItem(title: "Приложения", image: nil, tag: 2)

        tabs.viewControllers = [
            wrapped(remote),
            wrapped(trackpad),
            wrapped(apps)
        ]
        navigationController?.setViewControllers([tabs], animated: true)
    }

    private func wrapped(_ controller: UIViewController) -> UINavigationController {
        let navigation = UINavigationController(rootViewController: controller)
        navigation.navigationBar.barStyle = .black
        navigation.navigationBar.isTranslucent = false
        return navigation
    }
}

extension ConnectViewController: UITableViewDataSource, UITableViewDelegate {

    func numberOfSections(in tableView: UITableView) -> Int {
        let known = knownHostsForSection()
        return known.isEmpty ? 1 : 2
    }

    private func knownHostsForSection() -> [String] {
        session.store.knownHosts.filter { host in
            !discovered.contains { tv in tv.ip == host }
        }
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        if section == 0 && !discovered.isEmpty {
            return "Найденные в сети"
        }
        return "Последние подключения"
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if section == 0 && !discovered.isEmpty {
            return discovered.count
        }
        return knownHostsForSection().count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        if indexPath.section == 0 && !discovered.isEmpty {
            let tv = discovered[indexPath.row]
            cell.textLabel?.text = "\(tv.name)\n\(tv.ip)"
            cell.textLabel?.numberOfLines = 2
        } else {
            cell.textLabel?.text = knownHostsForSection()[indexPath.row]
            cell.textLabel?.numberOfLines = 1
        }
        cell.textLabel?.textColor = Theme.text
        cell.backgroundColor = .clear
        cell.tintColor = Theme.accent
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let host: String
        if indexPath.section == 0 && !discovered.isEmpty {
            host = discovered[indexPath.row].ip
        } else {
            host = knownHostsForSection()[indexPath.row]
        }
        connect(host: host)
    }
}
