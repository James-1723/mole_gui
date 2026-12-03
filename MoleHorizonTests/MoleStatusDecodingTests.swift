import XCTest
@testable import MoleHorizon

final class MoleStatusDecodingTests: XCTestCase {
    func testDecodesFullStatusJSON() throws {
        let json = """
        {
          "collected_at": "2026-12-03T15:29:04.882106+08:00",
          "host": "TestMacBookPro.local",
          "platform": "darwin 27.2.1",
          "uptime": "1d 12h",
          "uptime_seconds": 131633,
          "procs": 1039,
          "hardware": {
            "model": "MacBook Pro",
            "cpu_model": "Apple M4 Pro",
            "total_ram": "24.0 GB",
            "disk_size": "926.4 GB",
            "os_version": "macOS 27.2.1",
            "refresh_rate": ""
          },
          "health_score": 97,
          "health_score_msg": "Excellent",
          "cpu": {
            "usage": 9.88,
            "per_core": [29.6, 19.7, 0.0],
            "load1": 2.44,
            "load5": 2.44,
            "load15": 2.56,
            "core_count": 12,
            "logical_cpu": 12,
            "p_core_count": 8,
            "e_core_count": 4
          },
          "gpu": [
            {
              "name": "Apple M4 Pro",
              "usage": -1,
              "memory_used": 0,
              "memory_total": 0,
              "core_count": 16,
              "note": "sppci_vendor_Apple"
            }
          ],
          "memory": {
            "used": 18804867072,
            "total": 25769803776,
            "available": 6964936704,
            "used_percent": 72.97,
            "swap_used": 406847488,
            "swap_total": 2147483648,
            "cached": 4884742144,
            "pressure": "normal"
          },
          "disks": [
            {
              "mount": "/",
              "device": "/dev/disk3s1s1",
              "used": 745266776618,
              "total": 994662584320,
              "used_percent": 74.92,
              "fstype": "apfs",
              "external": false,
              "smart_status": "verified",
              "purgeable": 29812626902
            }
          ],
          "trash_size": 0,
          "disk_io": { "read_rate": 1.2, "write_rate": 0.4 },
          "network": [
            { "name": "en0", "rx_rate_mbs": 0.1, "tx_rate_mbs": 0.2, "ip": "10.0.0.2" }
          ],
          "batteries": [
            {
              "percent": 92,
              "status": "discharging",
              "time_left": "8:01",
              "health": "Good",
              "cycle_count": 139,
              "capacity": 98
            }
          ],
          "thermal": {
            "cpu_temp": 0,
            "gpu_temp": 0,
            "battery_temp": 32.39,
            "fan_speed": 0,
            "fan_count": 0,
            "system_power": 0,
            "adapter_power": 0,
            "battery_power": -7.128
          },
          "top_processes": [
            {
              "pid": 597,
              "ppid": 1,
              "name": "WindowServer",
              "command": "WindowServer",
              "cpu": 43.6,
              "memory": 0.5,
              "memory_bytes": 116719616
            }
          ]
        }
        """

        let snapshot = try JSONDecoder().decode(MoleStatusSnapshot.self, from: Data(json.utf8))
        XCTAssertEqual(snapshot.host, "TestMacBookPro.local")
        XCTAssertEqual(snapshot.healthScore, 97)
        XCTAssertEqual(snapshot.cpu.pCoreCount, 8)
        XCTAssertEqual(snapshot.primaryDisk?.mount, "/")
        XCTAssertEqual(snapshot.primaryBattery?.percent, 92)
        XCTAssertEqual(snapshot.topProcesses.first?.name, "WindowServer")
    }

    func testDecodesInitialWatchSnapshotWithNullArrays() throws {
        let json = """
        {
          "collected_at": "2026-12-03T15:32:21.231933+08:00",
          "host": "MacMini.local",
          "health_score": 100,
          "health_score_msg": "Excellent",
          "gpu": null,
          "batteries": null,
          "top_processes": null,
          "network": null,
          "disks": null
        }
        """

        let snapshot = try JSONDecoder().decode(MoleStatusSnapshot.self, from: Data(json.utf8))
        XCTAssertEqual(snapshot.host, "MacMini.local")
        XCTAssertTrue(snapshot.gpu.isEmpty)
        XCTAssertTrue(snapshot.batteries.isEmpty)
        XCTAssertTrue(snapshot.topProcesses.isEmpty)
        XCTAssertNil(snapshot.primaryBattery)
    }
}
