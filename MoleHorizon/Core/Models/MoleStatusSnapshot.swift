import Foundation

/// Telemetry snapshot emitted by `mo status --json` and `mo status --watch`.
public struct MoleStatusSnapshot: Codable, Equatable, Sendable {
    public let collectedAt: String
    public let host: String
    public let platform: String
    public let uptime: String
    public let uptimeSeconds: Int
    public let procs: Int
    public let hardware: HardwareInfo
    public let healthScore: Int
    public let healthScoreMsg: String
    public let cpu: CPUMetrics
    public let gpu: [GPUMetrics]
    public let memory: MemoryMetrics
    public let disks: [DiskMetrics]
    public let trashSize: UInt64
    public let diskIO: DiskIOMetrics
    public let network: [NetworkInterfaceMetrics]
    public let batteries: [BatteryMetrics]
    public let thermal: ThermalMetrics
    public let topProcesses: [ProcessMetrics]

    enum CodingKeys: String, CodingKey {
        case collectedAt = "collected_at"
        case host
        case platform
        case uptime
        case uptimeSeconds = "uptime_seconds"
        case procs
        case hardware
        case healthScore = "health_score"
        case healthScoreMsg = "health_score_msg"
        case cpu
        case gpu
        case memory
        case disks
        case trashSize = "trash_size"
        case diskIO = "disk_io"
        case network
        case batteries
        case thermal
        case topProcesses = "top_processes"
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        collectedAt = try container.decodeIfPresent(String.self, forKey: .collectedAt) ?? ""
        host = try container.decodeIfPresent(String.self, forKey: .host) ?? "Mac"
        platform = try container.decodeIfPresent(String.self, forKey: .platform) ?? ""
        uptime = try container.decodeIfPresent(String.self, forKey: .uptime) ?? ""
        uptimeSeconds = try container.decodeIfPresent(Int.self, forKey: .uptimeSeconds) ?? 0
        procs = try container.decodeIfPresent(Int.self, forKey: .procs) ?? 0
        hardware = try container.decodeIfPresent(HardwareInfo.self, forKey: .hardware) ?? .empty
        healthScore = try container.decodeIfPresent(Int.self, forKey: .healthScore) ?? 0
        healthScoreMsg = try container.decodeIfPresent(String.self, forKey: .healthScoreMsg) ?? ""
        cpu = try container.decodeIfPresent(CPUMetrics.self, forKey: .cpu) ?? .empty
        gpu = try container.decodeIfPresent([GPUMetrics].self, forKey: .gpu) ?? []
        memory = try container.decodeIfPresent(MemoryMetrics.self, forKey: .memory) ?? .empty
        disks = try container.decodeIfPresent([DiskMetrics].self, forKey: .disks) ?? []
        trashSize = try container.decodeIfPresent(UInt64.self, forKey: .trashSize) ?? 0
        diskIO = try container.decodeIfPresent(DiskIOMetrics.self, forKey: .diskIO) ?? .empty
        network = try container.decodeIfPresent([NetworkInterfaceMetrics].self, forKey: .network) ?? []
        batteries = try container.decodeIfPresent([BatteryMetrics].self, forKey: .batteries) ?? []
        thermal = try container.decodeIfPresent(ThermalMetrics.self, forKey: .thermal) ?? .empty
        topProcesses = try container.decodeIfPresent([ProcessMetrics].self, forKey: .topProcesses) ?? []
    }

    public init(
        collectedAt: String,
        host: String,
        platform: String,
        uptime: String,
        uptimeSeconds: Int,
        procs: Int,
        hardware: HardwareInfo,
        healthScore: Int,
        healthScoreMsg: String,
        cpu: CPUMetrics,
        gpu: [GPUMetrics],
        memory: MemoryMetrics,
        disks: [DiskMetrics],
        trashSize: UInt64,
        diskIO: DiskIOMetrics,
        network: [NetworkInterfaceMetrics],
        batteries: [BatteryMetrics],
        thermal: ThermalMetrics,
        topProcesses: [ProcessMetrics]
    ) {
        self.collectedAt = collectedAt
        self.host = host
        self.platform = platform
        self.uptime = uptime
        self.uptimeSeconds = uptimeSeconds
        self.procs = procs
        self.hardware = hardware
        self.healthScore = healthScore
        self.healthScoreMsg = healthScoreMsg
        self.cpu = cpu
        self.gpu = gpu
        self.memory = memory
        self.disks = disks
        self.trashSize = trashSize
        self.diskIO = diskIO
        self.network = network
        self.batteries = batteries
        self.thermal = thermal
        self.topProcesses = topProcesses
    }

    public var primaryDisk: DiskMetrics? {
        disks.first(where: { $0.mount == "/" }) ?? disks.first(where: { !$0.external }) ?? disks.first
    }

    public var primaryBattery: BatteryMetrics? {
        batteries.first
    }

    public var primaryNetwork: NetworkInterfaceMetrics? {
        network.first(where: { !$0.ip.isEmpty }) ?? network.first
    }
}

public struct HardwareInfo: Codable, Equatable, Sendable {
    public let model: String
    public let cpuModel: String
    public let totalRAM: String
    public let diskSize: String
    public let osVersion: String
    public let refreshRate: String

    enum CodingKeys: String, CodingKey {
        case model
        case cpuModel = "cpu_model"
        case totalRAM = "total_ram"
        case diskSize = "disk_size"
        case osVersion = "os_version"
        case refreshRate = "refresh_rate"
    }

    public static let empty = HardwareInfo(
        model: "Mac",
        cpuModel: "Apple Silicon",
        totalRAM: "--",
        diskSize: "--",
        osVersion: "macOS",
        refreshRate: ""
    )

    public init(
        model: String,
        cpuModel: String,
        totalRAM: String,
        diskSize: String,
        osVersion: String,
        refreshRate: String
    ) {
        self.model = model
        self.cpuModel = cpuModel
        self.totalRAM = totalRAM
        self.diskSize = diskSize
        self.osVersion = osVersion
        self.refreshRate = refreshRate
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        model = try container.decodeIfPresent(String.self, forKey: .model) ?? "Mac"
        cpuModel = try container.decodeIfPresent(String.self, forKey: .cpuModel) ?? ""
        totalRAM = try container.decodeIfPresent(String.self, forKey: .totalRAM) ?? ""
        diskSize = try container.decodeIfPresent(String.self, forKey: .diskSize) ?? ""
        osVersion = try container.decodeIfPresent(String.self, forKey: .osVersion) ?? ""
        refreshRate = try container.decodeIfPresent(String.self, forKey: .refreshRate) ?? ""
    }
}

public struct CPUMetrics: Codable, Equatable, Sendable {
    public let usage: Double
    public let perCore: [Double]
    public let load1: Double
    public let load5: Double
    public let load15: Double
    public let coreCount: Int
    public let logicalCPU: Int
    public let pCoreCount: Int
    public let eCoreCount: Int

    enum CodingKeys: String, CodingKey {
        case usage
        case perCore = "per_core"
        case load1
        case load5
        case load15
        case coreCount = "core_count"
        case logicalCPU = "logical_cpu"
        case pCoreCount = "p_core_count"
        case eCoreCount = "e_core_count"
    }

    public static let empty = CPUMetrics(
        usage: 0,
        perCore: [],
        load1: 0,
        load5: 0,
        load15: 0,
        coreCount: 0,
        logicalCPU: 0,
        pCoreCount: 0,
        eCoreCount: 0
    )

    public init(
        usage: Double,
        perCore: [Double],
        load1: Double,
        load5: Double,
        load15: Double,
        coreCount: Int,
        logicalCPU: Int,
        pCoreCount: Int,
        eCoreCount: Int
    ) {
        self.usage = usage
        self.perCore = perCore
        self.load1 = load1
        self.load5 = load5
        self.load15 = load15
        self.coreCount = coreCount
        self.logicalCPU = logicalCPU
        self.pCoreCount = pCoreCount
        self.eCoreCount = eCoreCount
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        usage = try container.decodeIfPresent(Double.self, forKey: .usage) ?? 0
        perCore = try container.decodeIfPresent([Double].self, forKey: .perCore) ?? []
        load1 = try container.decodeIfPresent(Double.self, forKey: .load1) ?? 0
        load5 = try container.decodeIfPresent(Double.self, forKey: .load5) ?? 0
        load15 = try container.decodeIfPresent(Double.self, forKey: .load15) ?? 0
        coreCount = try container.decodeIfPresent(Int.self, forKey: .coreCount) ?? 0
        logicalCPU = try container.decodeIfPresent(Int.self, forKey: .logicalCPU) ?? 0
        pCoreCount = try container.decodeIfPresent(Int.self, forKey: .pCoreCount) ?? 0
        eCoreCount = try container.decodeIfPresent(Int.self, forKey: .eCoreCount) ?? 0
    }
}

public struct GPUMetrics: Codable, Equatable, Sendable {
    public let name: String
    public let usage: Double
    public let memoryUsed: UInt64
    public let memoryTotal: UInt64
    public let coreCount: Int
    public let note: String

    enum CodingKeys: String, CodingKey {
        case name
        case usage
        case memoryUsed = "memory_used"
        case memoryTotal = "memory_total"
        case coreCount = "core_count"
        case note
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? ""
        usage = try container.decodeIfPresent(Double.self, forKey: .usage) ?? -1
        memoryUsed = try container.decodeIfPresent(UInt64.self, forKey: .memoryUsed) ?? 0
        memoryTotal = try container.decodeIfPresent(UInt64.self, forKey: .memoryTotal) ?? 0
        coreCount = try container.decodeIfPresent(Int.self, forKey: .coreCount) ?? 0
        note = try container.decodeIfPresent(String.self, forKey: .note) ?? ""
    }
}

public struct MemoryMetrics: Codable, Equatable, Sendable {
    public let used: UInt64
    public let total: UInt64
    public let available: UInt64
    public let usedPercent: Double
    public let swapUsed: UInt64
    public let swapTotal: UInt64
    public let cached: UInt64
    public let pressure: String

    enum CodingKeys: String, CodingKey {
        case used
        case total
        case available
        case usedPercent = "used_percent"
        case swapUsed = "swap_used"
        case swapTotal = "swap_total"
        case cached
        case pressure
    }

    public static let empty = MemoryMetrics(
        used: 0,
        total: 0,
        available: 0,
        usedPercent: 0,
        swapUsed: 0,
        swapTotal: 0,
        cached: 0,
        pressure: "normal"
    )

    public init(
        used: UInt64,
        total: UInt64,
        available: UInt64,
        usedPercent: Double,
        swapUsed: UInt64,
        swapTotal: UInt64,
        cached: UInt64,
        pressure: String
    ) {
        self.used = used
        self.total = total
        self.available = available
        self.usedPercent = usedPercent
        self.swapUsed = swapUsed
        self.swapTotal = swapTotal
        self.cached = cached
        self.pressure = pressure
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        used = try container.decodeIfPresent(UInt64.self, forKey: .used) ?? 0
        total = try container.decodeIfPresent(UInt64.self, forKey: .total) ?? 0
        available = try container.decodeIfPresent(UInt64.self, forKey: .available) ?? 0
        usedPercent = try container.decodeIfPresent(Double.self, forKey: .usedPercent) ?? 0
        swapUsed = try container.decodeIfPresent(UInt64.self, forKey: .swapUsed) ?? 0
        swapTotal = try container.decodeIfPresent(UInt64.self, forKey: .swapTotal) ?? 0
        cached = try container.decodeIfPresent(UInt64.self, forKey: .cached) ?? 0
        pressure = try container.decodeIfPresent(String.self, forKey: .pressure) ?? "normal"
    }
}

public struct DiskMetrics: Codable, Equatable, Sendable, Identifiable {
    public var id: String { "\(device)-\(mount)" }

    public let mount: String
    public let device: String
    public let used: UInt64
    public let total: UInt64
    public let usedPercent: Double
    public let fstype: String
    public let external: Bool
    public let smartStatus: String
    public let purgeable: UInt64?

    enum CodingKeys: String, CodingKey {
        case mount
        case device
        case used
        case total
        case usedPercent = "used_percent"
        case fstype
        case external
        case smartStatus = "smart_status"
        case purgeable
    }

    public init(
        mount: String,
        device: String,
        used: UInt64,
        total: UInt64,
        usedPercent: Double,
        fstype: String,
        external: Bool,
        smartStatus: String,
        purgeable: UInt64?
    ) {
        self.mount = mount
        self.device = device
        self.used = used
        self.total = total
        self.usedPercent = usedPercent
        self.fstype = fstype
        self.external = external
        self.smartStatus = smartStatus
        self.purgeable = purgeable
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        mount = try container.decodeIfPresent(String.self, forKey: .mount) ?? "/"
        device = try container.decodeIfPresent(String.self, forKey: .device) ?? ""
        used = try container.decodeIfPresent(UInt64.self, forKey: .used) ?? 0
        total = try container.decodeIfPresent(UInt64.self, forKey: .total) ?? 0
        usedPercent = try container.decodeIfPresent(Double.self, forKey: .usedPercent) ?? 0
        fstype = try container.decodeIfPresent(String.self, forKey: .fstype) ?? ""
        external = try container.decodeIfPresent(Bool.self, forKey: .external) ?? false
        smartStatus = try container.decodeIfPresent(String.self, forKey: .smartStatus) ?? ""
        purgeable = try container.decodeIfPresent(UInt64.self, forKey: .purgeable)
    }
}

public struct DiskIOMetrics: Codable, Equatable, Sendable {
    public let readRate: Double
    public let writeRate: Double

    enum CodingKeys: String, CodingKey {
        case readRate = "read_rate"
        case writeRate = "write_rate"
    }

    public static let empty = DiskIOMetrics(readRate: 0, writeRate: 0)

    public init(readRate: Double, writeRate: Double) {
        self.readRate = readRate
        self.writeRate = writeRate
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        readRate = try container.decodeIfPresent(Double.self, forKey: .readRate) ?? 0
        writeRate = try container.decodeIfPresent(Double.self, forKey: .writeRate) ?? 0
    }
}

public struct NetworkInterfaceMetrics: Codable, Equatable, Sendable, Identifiable {
    public var id: String { name }

    public let name: String
    public let rxRateMbs: Double
    public let txRateMbs: Double
    public let ip: String

    enum CodingKeys: String, CodingKey {
        case name
        case rxRateMbs = "rx_rate_mbs"
        case txRateMbs = "tx_rate_mbs"
        case ip
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? ""
        rxRateMbs = try container.decodeIfPresent(Double.self, forKey: .rxRateMbs) ?? 0
        txRateMbs = try container.decodeIfPresent(Double.self, forKey: .txRateMbs) ?? 0
        ip = try container.decodeIfPresent(String.self, forKey: .ip) ?? ""
    }
}

public struct BatteryMetrics: Codable, Equatable, Sendable {
    public let percent: Double
    public let status: String
    public let timeLeft: String
    public let health: String
    public let cycleCount: Int
    public let capacity: Int

    enum CodingKeys: String, CodingKey {
        case percent
        case status
        case timeLeft = "time_left"
        case health
        case cycleCount = "cycle_count"
        case capacity
    }

    public init(
        percent: Double,
        status: String,
        timeLeft: String,
        health: String,
        cycleCount: Int,
        capacity: Int
    ) {
        self.percent = percent
        self.status = status
        self.timeLeft = timeLeft
        self.health = health
        self.cycleCount = cycleCount
        self.capacity = capacity
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        percent = try container.decodeIfPresent(Double.self, forKey: .percent) ?? 0
        status = try container.decodeIfPresent(String.self, forKey: .status) ?? ""
        timeLeft = try container.decodeIfPresent(String.self, forKey: .timeLeft) ?? ""
        health = try container.decodeIfPresent(String.self, forKey: .health) ?? ""
        cycleCount = try container.decodeIfPresent(Int.self, forKey: .cycleCount) ?? 0
        capacity = try container.decodeIfPresent(Int.self, forKey: .capacity) ?? 0
    }
}

public struct ThermalMetrics: Codable, Equatable, Sendable {
    public let cpuTemp: Double
    public let gpuTemp: Double
    public let batteryTemp: Double
    public let fanSpeed: Int
    public let fanCount: Int
    public let systemPower: Double
    public let adapterPower: Double
    public let batteryPower: Double

    enum CodingKeys: String, CodingKey {
        case cpuTemp = "cpu_temp"
        case gpuTemp = "gpu_temp"
        case batteryTemp = "battery_temp"
        case fanSpeed = "fan_speed"
        case fanCount = "fan_count"
        case systemPower = "system_power"
        case adapterPower = "adapter_power"
        case batteryPower = "battery_power"
    }

    public static let empty = ThermalMetrics(
        cpuTemp: 0,
        gpuTemp: 0,
        batteryTemp: 0,
        fanSpeed: 0,
        fanCount: 0,
        systemPower: 0,
        adapterPower: 0,
        batteryPower: 0
    )

    public init(
        cpuTemp: Double,
        gpuTemp: Double,
        batteryTemp: Double,
        fanSpeed: Int,
        fanCount: Int,
        systemPower: Double,
        adapterPower: Double,
        batteryPower: Double
    ) {
        self.cpuTemp = cpuTemp
        self.gpuTemp = gpuTemp
        self.batteryTemp = batteryTemp
        self.fanSpeed = fanSpeed
        self.fanCount = fanCount
        self.systemPower = systemPower
        self.adapterPower = adapterPower
        self.batteryPower = batteryPower
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        cpuTemp = try container.decodeIfPresent(Double.self, forKey: .cpuTemp) ?? 0
        gpuTemp = try container.decodeIfPresent(Double.self, forKey: .gpuTemp) ?? 0
        batteryTemp = try container.decodeIfPresent(Double.self, forKey: .batteryTemp) ?? 0
        fanSpeed = try container.decodeIfPresent(Int.self, forKey: .fanSpeed) ?? 0
        fanCount = try container.decodeIfPresent(Int.self, forKey: .fanCount) ?? 0
        systemPower = try container.decodeIfPresent(Double.self, forKey: .systemPower) ?? 0
        adapterPower = try container.decodeIfPresent(Double.self, forKey: .adapterPower) ?? 0
        batteryPower = try container.decodeIfPresent(Double.self, forKey: .batteryPower) ?? 0
    }
}

public struct ProcessMetrics: Codable, Equatable, Sendable, Identifiable {
    public var id: Int { pid }

    public let pid: Int
    public let ppid: Int
    public let name: String
    public let command: String
    public let cpu: Double
    public let memory: Double
    public let memoryBytes: UInt64

    enum CodingKeys: String, CodingKey {
        case pid
        case ppid
        case name
        case command
        case cpu
        case memory
        case memoryBytes = "memory_bytes"
    }

    public init(
        pid: Int,
        ppid: Int,
        name: String,
        command: String,
        cpu: Double,
        memory: Double,
        memoryBytes: UInt64
    ) {
        self.pid = pid
        self.ppid = ppid
        self.name = name
        self.command = command
        self.cpu = cpu
        self.memory = memory
        self.memoryBytes = memoryBytes
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        pid = try container.decodeIfPresent(Int.self, forKey: .pid) ?? 0
        ppid = try container.decodeIfPresent(Int.self, forKey: .ppid) ?? 0
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? ""
        command = try container.decodeIfPresent(String.self, forKey: .command) ?? ""
        cpu = try container.decodeIfPresent(Double.self, forKey: .cpu) ?? 0
        memory = try container.decodeIfPresent(Double.self, forKey: .memory) ?? 0
        memoryBytes = try container.decodeIfPresent(UInt64.self, forKey: .memoryBytes) ?? 0
    }
}

public enum HorizonByteFormatter {
    public static func format(_ bytes: UInt64) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(clamping: bytes), countStyle: .file)
    }
}
