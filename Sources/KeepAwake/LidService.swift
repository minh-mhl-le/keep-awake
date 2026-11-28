import Darwin
import Foundation

enum LidService {
    private static let socketPath = "/var/run/com.minh.keepawake.sock"

    static func read() throws -> Bool {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        process.arguments = ["-g"]
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0,
              let text = String(data: data, encoding: .utf8) else {
            throw LidError.message("Could not read the sleep setting.")
        }
        for line in text.split(separator: "\n") {
            let fields = line.split(whereSeparator: \.isWhitespace)
            if fields.count == 2, fields[0] == "SleepDisabled" {
                if fields[1] == "1" { return true }
                if fields[1] == "0" { return false }
            }
        }
        // pmset omits the system-wide setting when it has its default value.
        return false
    }

    static func set(_ enabled: Bool) async throws -> Bool {
        try await Task.detached {
            let descriptor = socket(AF_UNIX, SOCK_STREAM, 0)
            guard descriptor >= 0 else { throw LidError.message("Could not connect to the sleep helper.") }
            defer { close(descriptor) }
            var noSigPipe: Int32 = 1
            guard setsockopt(descriptor, SOL_SOCKET, SO_NOSIGPIPE, &noSigPipe, socklen_t(MemoryLayout<Int32>.size)) == 0 else {
                throw LidError.message("Could not configure the sleep helper connection.")
            }
            var timeout = timeval(tv_sec: 15, tv_usec: 0)
            _ = setsockopt(descriptor, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
            _ = setsockopt(descriptor, SOL_SOCKET, SO_SNDTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
            var address = sockaddr_un()
            address.sun_family = sa_family_t(AF_UNIX)
            let path = Array(socketPath.utf8CString)
            guard path.count <= MemoryLayout.size(ofValue: address.sun_path) else {
                throw LidError.message("The sleep helper address is invalid.")
            }
            withUnsafeMutableBytes(of: &address.sun_path) { bytes in
                bytes.copyBytes(from: path.map { UInt8(bitPattern: $0) })
            }
            address.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
            let connected = withUnsafePointer(to: &address) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    connect(descriptor, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
                }
            }
            guard connected == 0 else { throw LidError.message("Sleep helper unavailable. Run the installer to set it up.") }
            var peerUID: uid_t = 0
            var peerGID: gid_t = 0
            guard getpeereid(descriptor, &peerUID, &peerGID) == 0, peerUID == 0 else {
                throw LidError.message("The sleep helper could not be verified.")
            }
            var request: UInt8 = enabled ? 49 : 48
            guard write(descriptor, &request, 1) == 1 else { throw LidError.message("Could not send the sleep setting.") }
            var response: UInt8 = 0
            guard Darwin.read(descriptor, &response, 1) == 1, response == 49 else {
                throw LidError.message("The sleep helper could not change the setting.")
            }
            let actual = try read()
            guard actual == enabled else { throw LidError.message("The sleep setting did not change.") }
            return actual
        }.value
    }
}

enum LidError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self { case .message(let message): return message }
    }
}
