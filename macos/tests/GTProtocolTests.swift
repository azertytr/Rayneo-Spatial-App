import Foundation

@main
struct GTProtocolTests {
    static func main() {
        var bytes = [UInt8](repeating: 0, count: 64)
        bytes[0] = 0x99; bytes[1] = 0x65; bytes[2] = 0x40
        // Little-endian IEEE-754 fields, exactly matching gt_protocol.cpp offsets.
        func put(_ value: Float, at offset: Int) {
            var bits = value.bitPattern.littleEndian
            withUnsafeBytes(of: &bits) { bytes.replaceSubrange(offset..<(offset + 4), with: $0) }
        }
        put(-1.25, at: 4); put(2.5, at: 8); put(-3.75, at: 12)
        put(4.5, at: 16); put(-5.5, at: 20); put(6.5, at: 24)
        put(21.25, at: 28); put(7.5, at: 32); put(-8.5, at: 36)
        bytes.replaceSubrange(40..<44, with: [0x78, 0x56, 0x34, 0x12])
        put(9.5, at: 52)
        let decoded = decodeGTReport(bytes)
        expect(decoded.kind == .imu, "valid report")
        expect(decoded.imu.accel.x == -1.25 && decoded.imu.accel.y == 2.5 && decoded.imu.accel.z == -3.75, "accel signed LE values")
        expect(decoded.imu.gyro.x == 4.5 && decoded.imu.gyro.y == -5.5 && decoded.imu.gyro.z == 6.5, "gyro signed values")
        expect(decoded.imu.mag.x == 7.5 && decoded.imu.mag.y == -8.5 && decoded.imu.mag.z == 9.5, "mag offsets")
        expect(decoded.imu.temperatureC == 21.25 && decoded.imu.tick100us == 0x12345678, "temperature and LE tick")
        expect(decodeGTReport(Array(bytes.dropLast())).kind == .other, "truncated carrier")
        expect(decodeGTReport([0x00] + bytes).kind == .imu, "optional leading report ID")
        expect(decodeGTReport([0x00, 0x99] + Array(bytes.dropFirst(2))).kind == .other, "invalid report-ID framing")
        var wrongHeader = bytes; wrongHeader[0] = 0x98
        expect(decodeGTReport(wrongHeader).kind == .other, "wrong header")
        var unsupported = bytes; unsupported[1] = 0x66
        expect(decodeGTReport(unsupported).kind == .other, "unsupported report tag")
        var ack = [UInt8](repeating: 0, count: 9)
        ack[0] = 0x99; ack[1] = 0xc8; ack[2] = 0x40; ack[8] = 0x19
        expect(decodeGTReport(ack).ackCommand == 0x19 && decodeGTReport(ack).kind == .ack, "ack command")
        expect(decodeGTReport(Array(ack.prefix(4))).kind == .ack, "short ack supported upstream")
        expect(decodeGTReport([]).kind == .other, "empty report")
        expect(decoded.boardID == 0x40, "board id")
        put(Float.nan, at: 4)
        expect(decodeGTReport(bytes).kind == .other, "reject nonfinite accel")
        put(0, at: 4); put(Float.infinity, at: 52)
        expect(decodeGTReport(bytes).kind == .other, "reject nonfinite mag")
        print("PASS: 16 GT protocol assertions (synthetic packets; not live hardware)")
    }
    static func expect(_ condition: @autoclosure () -> Bool, _ label: String) {
        guard condition() else { fputs("FAIL: \(label)\n", stderr); exit(1) }
    }
}
