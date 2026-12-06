import Darwin
import Foundation

/// Lets one update check or install run at a time, in this copy of Chargectl and any other the
/// same user runs. An exclusive flock(2) on a file: the system releases it when the process ends,
/// so neither a crash nor quitting into the new version leaves it held.
nonisolated final class UpdateLock {
    private let descriptor: Int32

    private init(descriptor: Int32) {
        self.descriptor = descriptor
    }

    /// Takes the lock at path, creating the file; nil while someone else holds it. Throws when the
    /// file cannot be opened, so a broken lock stops updates rather than letting two run.
    static func take(at path: String) throws -> UpdateLock? {
        let descriptor = open(path, O_RDWR | O_CREAT | O_CLOEXEC, 0o600)
        guard descriptor >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        guard flock(descriptor, LOCK_EX | LOCK_NB) == 0 else {
            let error = errno
            close(descriptor)
            if error == EWOULDBLOCK { return nil }
            throw POSIXError(POSIXErrorCode(rawValue: error) ?? .EIO)
        }
        return UpdateLock(descriptor: descriptor)
    }

    /// Closing the file releases the lock.
    deinit {
        close(descriptor)
    }
}
