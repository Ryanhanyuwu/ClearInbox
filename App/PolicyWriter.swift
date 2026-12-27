import Foundation

extension Policy {
    func publish(to url: URL? = Policy.file) throws {
        guard let file = url else { throw CocoaError(.fileNoSuchFile) }
        try JSONEncoder().encode(self).write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}
