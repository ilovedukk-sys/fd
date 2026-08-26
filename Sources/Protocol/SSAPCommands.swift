import Foundation

enum SSAP {
    static let turnOff = "ssap://system/turnOff"
    static let volumeUp = "ssap://audio/volumeUp"
    static let volumeDown = "ssap://audio/volumeDown"
    static let setMute = "ssap://audio/setMute"
    static let volumeStatus = "ssap://audio/getStatus"
    static let channelUp = "ssap://tv/channelUp"
    static let channelDown = "ssap://tv/channelDown"
    static let openChannel = "ssap://tv/openChannel"
    static let channelList = "ssap://tv/getChannelList"
    static let mediaPlay = "ssap://media.player/play"
    static let mediaPause = "ssap://media.player/pause"
    static let mediaStop = "ssap://media.player/stop"
    static let mediaRewind = "ssap://media.player/rewind"
    static let mediaFastForward = "ssap://media.player/fastForward"
    static let launchApp = "ssap://system.launcher/open"
    static let installedApps = "ssap://com.webos.applicationManager/getApps"
    static let foregroundApp = "ssap://com.webos.applicationManager/getForegroundAppInfo"
    static let signKeyboard = "ssap://com.webos.service.ime/register/signKeyboard"
    static let toast = "ssap://system.notifications/createToast"
}

struct InstalledApp: Equatable {
    let id: String
    let title: String
    let iconPath: String?
}

extension LGWebOSClient {

    func sendCommand(_ uri: String) {
        request(uri: uri)
    }

    func powerOff() {
        sendCommand(SSAP.turnOff)
    }

    func volumeUp() {
        sendCommand(SSAP.volumeUp)
    }

    func volumeDown() {
        sendCommand(SSAP.volumeDown)
    }

    func setMuted(_ muted: Bool) {
        request(uri: SSAP.setMute, payload: ["mute": muted])
    }

    func volumeStatus(completion: @escaping (Result<(volume: Int, muted: Bool), LGError>) -> Void) {
        request(uri: SSAP.volumeStatus) { result in
            switch result {
            case .success(let payload):
                let volume = (payload["volume"] as? NSNumber)?.intValue ?? 0
                let muted = (payload["muted"] as? NSNumber)?.boolValue ?? false
                completion(.success((volume, muted)))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    func channelUp() {
        sendCommand(SSAP.channelUp)
    }

    func channelDown() {
        sendCommand(SSAP.channelDown)
    }

    func openChannel(number: String, completion: ((Result<[String: Any], LGError>) -> Void)? = nil) {
        request(uri: SSAP.openChannel, payload: ["channelNumber": number], completion: completion)
    }

    func play() {
        sendCommand(SSAP.mediaPlay)
    }

    func pause() {
        sendCommand(SSAP.mediaPause)
    }

    func stopMedia() {
        sendCommand(SSAP.mediaStop)
    }

    func rewind() {
        sendCommand(SSAP.mediaRewind)
    }

    func fastForward() {
        sendCommand(SSAP.mediaFastForward)
    }

    func launch(appId: String, completion: ((Result<[String: Any], LGError>) -> Void)? = nil) {
        request(uri: SSAP.launchApp, payload: ["id": appId], completion: completion)
    }

    func installedApps(completion: @escaping (Result<[InstalledApp], LGError>) -> Void) {
        request(uri: SSAP.installedApps) { result in
            switch result {
            case .success(let payload):
                let rawList = payload["apps"] as? [[String: Any]] ?? []
                let apps = rawList.compactMap { item -> InstalledApp? in
                    guard let id = item["id"] as? String, !id.isEmpty else { return nil }
                    let title = item["title"] as? String ?? id
                    let icon = (item["largeIcon"] as? String) ?? (item["icon"] as? String)
                    return InstalledApp(id: id, title: title, iconPath: icon)
                }
                completion(.success(apps))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    func showToast(_ message: String) {
        request(uri: SSAP.toast, payload: ["message": message])
    }
}
