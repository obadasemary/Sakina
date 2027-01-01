import Darwin
import Security

public enum LoginSession {
    public static var identifier: String? {
        var size = 0
        guard sysctlbyname("kern.bootsessionuuid", nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var boot = [UInt8](repeating: 0, count: size)
        guard sysctlbyname("kern.bootsessionuuid", &boot, &size, nil, 0) == 0 else { return nil }
        var session = SecuritySessionId()
        var attributes = SessionAttributeBits()
        guard SessionGetInfo(callerSecuritySession, &session, &attributes) == errSecSuccess else { return nil }
        return String(decoding: boot.prefix { $0 != 0 }, as: UTF8.self) + "/\(session)"
    }
}
