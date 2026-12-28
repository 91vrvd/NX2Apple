import Foundation

/// Controller emulation style mapped directly to nxnative's NPad / Joy-Con layer.
package enum PhonePadMode: UInt8, CaseIterable, Codable, Identifiable, Sendable {
    case pro = 0
    case joyLeft = 1
    case joyRight = 2
    case joyDual = 3

    package var id: UInt8 { rawValue }

    package var displayNameZH: String {
        switch self {
        case .pro: return "Pro 手柄"
        case .joyLeft: return "左 Joy-Con"
        case .joyRight: return "右 Joy-Con"
        case .joyDual: return "双 Joy-Con"
        }
    }

    package var displayNameEN: String {
        switch self {
        case .pro: return "Pro Controller"
        case .joyLeft: return "Left Joy-Con"
        case .joyRight: return "Right Joy-Con"
        case .joyDual: return "Dual Joy-Con"
        }
    }

    package var apiName: String {
        switch self {
        case .pro: return "pro"
        case .joyLeft: return "joy_l"
        case .joyRight: return "joy_r"
        case .joyDual: return "joy_dual"
        }
    }

    package static func fromAPI(_ raw: String) -> PhonePadMode {
        switch raw {
        case "joy_l": return .joyLeft
        case "joy_r": return .joyRight
        case "joy_dual": return .joyDual
        default: return .pro
        }
    }
}

/// Transport mode presented in QR code to phones.
package enum PhonePadTransportMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case httpsLocalCA = "https_local"   // Local HTTPS/WSS with auto-generated LAN CA (full iOS Safari 6-axis gyro + WakeLock)
    case httpLAN = "http_lan"           // Plain HTTP/WS on LAN (zero cert prompt, instant buttons/sticks)
    case customDomain = "custom_domain" // User-supplied domain / cert pointing to local LAN IP

    package var id: String { rawValue }
}

/// Built-in controller layout templates for different games and grip styles.
package enum PhonePadTemplateID: String, CaseIterable, Codable, Identifiable, Sendable {
    case proClassic = "pro_classic"
    case joyconSideways = "joycon_sideways"
    case joyconVertical = "joycon_vertical"
    case retroDpad = "retro_dpad"
    case racingWheel = "racing_wheel"
    case motionSports = "motion_sports"
    case fightingSmash = "fighting_smash"
    case minimal = "minimal"
    case custom = "custom"

    package var id: String { rawValue }

    package var nameZH: String {
        switch self {
        case .proClassic: return "经典 Switch Pro 手柄"
        case .joyconSideways: return "Joy-Con 横握模式"
        case .joyconVertical: return "Joy-Con 竖握体感模式"
        case .retroDpad: return "2D 平台双控手柄"
        case .racingWheel: return "赛车方向盘手柄"
        case .motionSports: return "体感运动手柄"
        case .fightingSmash: return "格斗 / 大乱斗手柄"
        case .minimal: return "极简入门手柄"
        case .custom: return "完全自定义手柄"
        }
    }

    package var nameEN: String {
        switch self {
        case .proClassic: return "Classic Switch Pro"
        case .joyconSideways: return "Joy-Con Sideways"
        case .joyconVertical: return "Joy-Con Vertical Motion"
        case .retroDpad: return "Classic D-Pad"
        case .racingWheel: return "Racing Wheel"
        case .motionSports: return "Motion Sports"
        case .fightingSmash: return "Fighting / Smash"
        case .minimal: return "Minimal Beginner"
        case .custom: return "Custom Layout"
        }
    }

    package var recommendedMode: PhonePadMode {
        switch self {
        case .joyconSideways: return .joyLeft
        case .joyconVertical, .motionSports: return .joyRight
        default: return .pro
        }
    }

    package var descriptionZH: String {
        switch self {
        case .proClassic: return "全按键双摇杆 + 六轴体感，适合绝大多数主机游戏"
        case .joyconSideways: return "单手横握布局含 SL/SR，适合马力欧派对与多人合作"
        case .joyconVertical: return "竖屏单手持握挥拍/投掷，适合派对体感与运动游戏"
        case .retroDpad: return "超大十字方向键与 ABXY，适合马力欧惊奇等 2D 平台"
        case .racingWheel: return "大号漂移/道具键 + 倾斜方向盘体感，适合马力欧卡丁车"
        case .motionSports: return "超大安全握持区 + 挥动校准，适合 Switch Sports 体感"
        case .fightingSmash: return "超大攻击/必杀/跳跃/抓投键 + C 摇杆，适合任天堂大乱斗"
        case .minimal: return "只保留摇杆与核心按键，新手朋友扫码零门槛上手"
        case .custom: return "自由拖拽、缩放、改色、组合宏键的个人专属布局"
        }
    }
}

/// Live telemetry snapshot for one connected wireless phone controller.
package struct PhonePadDeviceSnapshot: Identifiable, Equatable, Sendable {
    package let id: String           // stable session token
    package var deviceId: UInt8      // 0..7 slot in bridge protocol
    package var preferredSlot: Int   // 0..7 user-ordered slot
    package var gamePlayerSlot: Int? // 0..7 actual slot assigned inside dmhost
    package var name: String
    package var platform: String     // "iOS", "Android", "Web"
    package var mode: PhonePadMode
    package var templateId: String
    package var connected: Bool
    package var rttMs: Int
    package var batteryPercent: Int? // 0..100 when browser exposes Battery API
    package var hasGyro: Bool
    package var gyroActive: Bool
    package var buttons: UInt32
    package var lx: Int16
    package var ly: Int16
    package var rx: Int16
    package var ry: Int16
    package var acc: (Float, Float, Float)
    package var gyro: (Float, Float, Float)
    package var connectedAt: Date
    package var lastPacketAt: Date
    package var remoteIP: String

    package init(
        id: String,
        deviceId: UInt8,
        preferredSlot: Int,
        gamePlayerSlot: Int? = nil,
        name: String,
        platform: String = "Web",
        mode: PhonePadMode = .pro,
        templateId: String = PhonePadTemplateID.proClassic.rawValue,
        connected: Bool = true,
        rttMs: Int = 0,
        batteryPercent: Int? = nil,
        hasGyro: Bool = false,
        gyroActive: Bool = false,
        buttons: UInt32 = 0,
        lx: Int16 = 0, ly: Int16 = 0, rx: Int16 = 0, ry: Int16 = 0,
        acc: (Float, Float, Float) = (0, 0, -1),
        gyro: (Float, Float, Float) = (0, 0, 0),
        connectedAt: Date = Date(),
        lastPacketAt: Date = Date(),
        remoteIP: String = ""
    ) {
        self.id = id
        self.deviceId = deviceId
        self.preferredSlot = preferredSlot
        self.gamePlayerSlot = gamePlayerSlot
        self.name = name
        self.platform = platform
        self.mode = mode
        self.templateId = templateId
        self.connected = connected
        self.rttMs = rttMs
        self.batteryPercent = batteryPercent
        self.hasGyro = hasGyro
        self.gyroActive = gyroActive
        self.buttons = buttons
        self.lx = lx; self.ly = ly; self.rx = rx; self.ry = ry
        self.acc = acc; self.gyro = gyro
        self.connectedAt = connectedAt
        self.lastPacketAt = lastPacketAt
        self.remoteIP = remoteIP
    }

    /// SF Symbol representing the connected controller's device form factor.
    package var deviceSymbol: String {
        let p = platform.lowercased()
        if p.contains("ipad") || p.contains("tablet") { return "ipad.landscape" }
        if p.contains("mac") || p.contains("win") || p.contains("pc") || p.contains("desktop") { return "desktopcomputer" }
        if p.contains("iphone") || p.contains("ios") || p.contains("android") { return "iphone.gen3" }
        return "gamecontroller"
    }

    /// Short Chinese label for device form factor.
    package var deviceCategoryLabel: String {
        let p = platform.lowercased()
        if p.contains("ipad") || p.contains("tablet") { return "平板" }
        if p.contains("mac") || p.contains("win") || p.contains("pc") || p.contains("desktop") { return "电脑" }
        if p.contains("iphone") || p.contains("ios") || p.contains("android") { return "手机" }
        return "网页"
    }

    package static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id && lhs.deviceId == rhs.deviceId && lhs.preferredSlot == rhs.preferredSlot &&
        lhs.gamePlayerSlot == rhs.gamePlayerSlot && lhs.name == rhs.name && lhs.platform == rhs.platform &&
        lhs.mode == rhs.mode && lhs.templateId == rhs.templateId && lhs.connected == rhs.connected &&
        lhs.rttMs == rhs.rttMs && lhs.batteryPercent == rhs.batteryPercent &&
        lhs.hasGyro == rhs.hasGyro && lhs.gyroActive == rhs.gyroActive &&
        lhs.buttons == rhs.buttons && lhs.lx == rhs.lx && lhs.ly == rhs.ly && lhs.rx == rhs.rx && lhs.ry == rhs.ry &&
        lhs.acc.0 == rhs.acc.0 && lhs.acc.1 == rhs.acc.1 && lhs.acc.2 == rhs.acc.2 &&
        lhs.gyro.0 == rhs.gyro.0 && lhs.gyro.1 == rhs.gyro.1 && lhs.gyro.2 == rhs.gyro.2 &&
        lhs.remoteIP == rhs.remoteIP
    }
}

/// Customizable layout record persisted as JSON and synced between Mac and phone browsers.
package struct PhonePadCustomLayout: Codable, Identifiable, Equatable, Sendable {
    package var id: String
    package var name: String
    package var baseTemplate: String
    package var orientation: String // "landscape" | "portrait"
    package var theme: String       // "dark_glass" | "neon_switch" | "retro_gray" | "minimal_clear"
    package var stickSensitivity: Double
    package var stickDeadzone: Double
    package var gyroSensitivity: Double
    package var hapticEnabled: Bool
    package var leftHanded: Bool
    package var controlsJSON: String // serialized array of control descriptors owned by the web layout engine
    package var updatedAt: Date

    package init(
        id: String = UUID().uuidString,
        name: String,
        baseTemplate: String = PhonePadTemplateID.proClassic.rawValue,
        orientation: String = "landscape",
        theme: String = "dark_glass",
        stickSensitivity: Double = 1.0,
        stickDeadzone: Double = 0.08,
        gyroSensitivity: Double = 1.0,
        hapticEnabled: Bool = true,
        leftHanded: Bool = false,
        controlsJSON: String = "[]",
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.baseTemplate = baseTemplate
        self.orientation = orientation
        self.theme = theme
        self.stickSensitivity = stickSensitivity
        self.stickDeadzone = stickDeadzone
        self.gyroSensitivity = gyroSensitivity
        self.hapticEnabled = hapticEnabled
        self.leftHanded = leftHanded
        self.controlsJSON = controlsJSON
        self.updatedAt = updatedAt
    }
}

/// Per-game binding: which template / controller mode to recommend when a phone joins for this title.
package struct PhonePadGameBinding: Codable, Equatable, Sendable {
    package var titleID: String
    package var gameName: String
    package var templateId: String
    package var mode: PhonePadMode

    package init(titleID: String, gameName: String, templateId: String, mode: PhonePadMode) {
        self.titleID = titleID
        self.gameName = gameName
        self.templateId = templateId
        self.mode = mode
    }
}

/// Persisted container for all custom layouts & per-game bindings.
package struct PhonePadLayoutArchive: Codable, Equatable, Sendable {
    package var version: Int = 1
    package var customLayouts: [PhonePadCustomLayout] = []
    package var gameBindings: [String: PhonePadGameBinding] = [:]

    package init(version: Int = 1, customLayouts: [PhonePadCustomLayout] = [], gameBindings: [String: PhonePadGameBinding] = [:]) {
        self.version = version
        self.customLayouts = customLayouts
        self.gameBindings = gameBindings
    }

    package static func defaultFileURL() -> URL {
        let appSup = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return appSup.appendingPathComponent("NX2Apple", isDirectory: true).appendingPathComponent("phonepad-layouts.json")
    }

    package static func load(from url: URL = defaultFileURL()) -> PhonePadLayoutArchive {
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(PhonePadLayoutArchive.self, from: data) else {
            return PhonePadLayoutArchive()
        }
        return decoded
    }

    package func save(to url: URL = defaultFileURL()) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(self)
        try data.write(to: url, options: .atomic)
    }
}

/// Active LAN network interface candidate shown in the Mac QR picker.
package struct PhonePadNetworkInterface: Identifiable, Equatable, Sendable {
    package var id: String { "\(name):\(ip)" }
    package let name: String      // e.g. "en0"
    package let label: String     // e.g. "Wi-Fi (en0)"
    package let ip: String        // e.g. "192.168.1.25"

    package init(name: String, label: String, ip: String) {
        self.name = name
        self.label = label
        self.ip = ip
    }
}

/// Generates clean 4-digit room PINs and 16-byte device session tokens.
package enum PhonePadSecurity {
    package static func generatePIN() -> String {
        String(format: "%04d", Int.random(in: 1000...9999))
    }

    package static func generateSessionSecret() -> String {
        var bytes = [UInt8](repeating: 0, count: 12)
        for i in bytes.indices { bytes[i] = UInt8.random(in: 0...255) }
        return bytes.map { String(format: "%02x", $0) }.joined()
    }
}
