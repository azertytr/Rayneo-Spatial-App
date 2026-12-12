import Foundation

struct GTVector3 { var x: Float = 0; var y: Float = 0; var z: Float = 0 }
struct GTIMUSample { var accel = GTVector3(); var gyro = GTVector3(); var mag = GTVector3(); var temperatureC: Float = 0; var tick100us: UInt32 = 0 }
enum GTReportKind { case imu, ack, other }
struct GTDecodedReport { var kind: GTReportKind = .other; var boardID: UInt8 = 0; var ackCommand: UInt8 = 0; var imu = GTIMUSample() }

func decodeGTReport(_ input: [UInt8]) -> GTDecodedReport {
    var result = GTDecodedReport()
    var data = input
    // hidapi may include report id 0 before the 99-prefixed protocol frame.
    if data.count >= 2 && data[0] == 0 && data[1] == 0x99 { data.removeFirst() }
    guard data.count >= 4, data[0] == 0x99 else { return result }
    result.boardID = data[2]
    if data[1] == 0xc8 { result.kind = .ack; result.ackCommand = data.count > 8 ? data[8] : 0; return result }
    guard data[1] == 0x65, data.count >= 64 else { return result }
    func f32(_ offset: Int) -> Float {
        let bits = UInt32(data[offset]) | UInt32(data[offset+1]) << 8 | UInt32(data[offset+2]) << 16 | UInt32(data[offset+3]) << 24
        return Float(bitPattern: bits)
    }
    func vector(_ offset: Int) -> GTVector3 { GTVector3(x: f32(offset), y: f32(offset+4), z: f32(offset+8)) }
    result.imu.accel = vector(4); result.imu.gyro = vector(16); result.imu.temperatureC = f32(28)
    result.imu.mag.x = f32(32); result.imu.mag.y = f32(36)
    result.imu.tick100us = UInt32(data[40]) | UInt32(data[41]) << 8 | UInt32(data[42]) << 16 | UInt32(data[43]) << 24
    result.imu.mag.z = f32(52)
    let v = [result.imu.accel.x,result.imu.accel.y,result.imu.accel.z,result.imu.gyro.x,result.imu.gyro.y,result.imu.gyro.z,result.imu.mag.x,result.imu.mag.y,result.imu.mag.z,result.imu.temperatureC]
    guard v.allSatisfy({ $0.isFinite }) else { return GTDecodedReport(boardID: result.boardID) }
    result.kind = .imu
    return result
}
