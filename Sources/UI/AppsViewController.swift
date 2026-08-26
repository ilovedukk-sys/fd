import UIKit

final class AppsViewController: UIViewController {

    private let session = AppSession.shared

    private var apps: [InstalledApp] = []
    private var iconCache: [String: UIImage] = [:]

    private var collectionView: UICollectionView!
    private let statusLabel = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.bg
        title = "Приложения"
        buildLayout()
        loadApps()
    }

    private func buildLayout() {
        statusLabel.textColor = Theme.secondaryText
        statusLabel.font = .systemFont(ofSize: 14)
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 0
        view.addSubview(statusLabel)

        let layout = UICollectionViewFlowLayout()
        layout.minimumInteritemSpacing = 12
        layout.minimumLineSpacing = 16
        layout.sectionInset = UIEdgeInsets(top: 12, left: 16, bottom: 24, right: 16)

        collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.backgroundColor = .clear
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.alwaysBounceVertical = true
        collectionView.register(AppCell.self, forCellWithReuseIdentifier: "app")

        let refresh = UIRefreshControl()
        refresh.tintColor = Theme.secondaryText
        refresh.addTarget(self, action: #selector(refreshPulled), for: .valueChanged)
        collectionView.refreshControl = refresh

        view.addSubview(collectionView)

        collectionView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            statusLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            statusLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            statusLabel.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 24),

            collectionView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    @objc private func refreshPulled() {
        loadApps { [weak self] in
            self?.collectionView.refreshControl?.endRefreshing()
        }
    }

    private func loadApps(completion: (() -> Void)? = nil) {
        statusLabel.text = "Загрузка приложений…"
        session.client.installedApps { [weak self] result in
            guard let self = self else { return }
            completion?()
            switch result {
            case .success(let apps):
                self.apps = apps.filter { app in
                    !app.id.hasPrefix("com.webos.app.home") && app.id != "com.webos.app.lg-home"
                }
                self.collectionView.reloadData()
                self.statusLabel.text = self.apps.isEmpty ? "Список приложений пуст" : nil
            case .failure(let error):
                self.statusLabel.text = error.localizedDescription
            }
        }
    }

    private func iconURL(for app: InstalledApp) -> URL? {
        guard let path = app.iconPath,
              let host = session.client.host else { return nil }
        return URL(string: "http://\(host):\(LGWebOSClient.port)\(path)")
    }

    private func loadIcon(for app: InstalledApp, indexPath: IndexPath) {
        guard let url = iconURL(for: app) else { return }
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let self = self,
                  let data = data,
                  let image = UIImage(data: data) else { return }
            DispatchQueue.main.async {
                self.iconCache[app.id] = image
                if let cell = self.collectionView.cellForItem(at: indexPath) as? AppCell {
                    cell.iconView.image = image
                }
            }
        }.resume()
    }
}

extension AppsViewController: UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        apps.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "app", for: indexPath) as! AppCell
        let app = apps[indexPath.item]
        cell.titleLabel.text = app.title
        if let cached = iconCache[app.id] {
            cell.iconView.image = cached
        } else {
            cell.iconView.image = nil
            loadIcon(for: app, indexPath: indexPath)
        }
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        Haptics.heavy()
        let app = apps[indexPath.item]
        session.client.launch(appId: app.id) { result in
            if case .failure(let error) = result {
                let alert = UIAlertController(title: app.title,
                                              message: error.localizedDescription,
                                              preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "OK", style: .cancel))
                self.present(alert, animated: true)
            }
        }
    }

    func collectionView(_ collectionView: UICollectionView,
                        layout collectionViewLayout: UICollectionViewLayout,
                        sizeForItemAt indexPath: IndexPath) -> CGSize {
        let width = (view.bounds.width - 32 - 24) / 3
        return CGSize(width: width, height: width + 30)
    }
}

final class AppCell: UICollectionViewCell {

    let iconView = UIImageView()
    let titleLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        iconView.contentMode = .scaleAspectFit
        iconView.layer.cornerRadius = 12
        iconView.clipsToBounds = true
        contentView.addSubview(iconView)

        titleLabel.font = .systemFont(ofSize: 11)
        titleLabel.textColor = Theme.text
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 2
        contentView.addSubview(titleLabel)

        iconView.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            iconView.topAnchor.constraint(equalTo: contentView.topAnchor),
            iconView.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            iconView.widthAnchor.constraint(equalTo: contentView.widthAnchor),
            iconView.heightAnchor.constraint(equalTo: iconView.widthAnchor),

            titleLabel.topAnchor.constraint(equalTo: iconView.bottomAnchor, constant: 4),
            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: -2),
            titleLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: 2),
            titleLabel.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }
}
