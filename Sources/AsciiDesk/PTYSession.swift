import Foundation
import Darwin

/// Minimal real shell session through a pseudo-terminal.
final class PTYSession {
    private var masterFD: Int32 = -1
    private var pid: pid_t = 0
    private var readSource: DispatchSourceRead?
    private let ioQueue = DispatchQueue(label: "com.asciidesk.pty.write")
    private let fdLock = NSLock()

    var onData: ((Data) -> Void)?
    var onExit: (() -> Void)?

    func start(cols: Int, rows: Int) {
        var ws = winsize(ws_row: UInt16(clamping: max(1, rows)), ws_col: UInt16(clamping: max(1, cols)), ws_xpixel: 0, ws_ypixel: 0)
        var master: Int32 = -1

        let environment = ProcessInfo.processInfo.environment
        let candidateShell = environment["SHELL"] ?? "/bin/zsh"
        let shell = FileManager.default.isExecutableFile(atPath: candidateShell) ? candidateShell : "/bin/sh"
        let home = NSHomeDirectory()
        // Allocate argv/envp before fork: the child can then use only low-level C/POSIX calls.
        let argStorage = [shell, "-l"].map { strdup($0) }
        var argv: [UnsafeMutablePointer<CChar>?] = argStorage
        argv.append(nil)
        var env = environment
        env["TERM"] = "xterm-256color"
        env["COLORTERM"] = "truecolor"
        env["HOME"] = home
        let envStorage = env.map { strdup("\($0.key)=\($0.value)") }
        var envp: [UnsafeMutablePointer<CChar>?] = envStorage
        envp.append(nil)

        let p = forkpty(&master, nil, nil, &ws)
        if p == 0 {
            _ = chdir(home)
            execve(shell, &argv, &envp)
            _exit(127)
        }
        for ptr in argStorage { if let ptr { free(ptr) } }
        for ptr in envStorage { if let ptr { free(ptr) } }
        guard p > 0, master >= 0 else {
            if master >= 0 { close(master) }
            onExit?()
            return
        }
        pid = p
        masterFD = master
        let flags = fcntl(master, F_GETFL)
        if flags >= 0 { _ = fcntl(master, F_SETFL, flags | O_NONBLOCK) }

        let src = DispatchSource.makeReadSource(fileDescriptor: master, queue: .main)
        src.setEventHandler { [weak self] in
            guard let self else { return }
            var buf = [UInt8](repeating: 0, count: 8192)
            while self.masterFD >= 0 {
                let n = read(self.masterFD, &buf, buf.count)
                if n > 0 {
                    self.onData?(Data(buf[0..<n]))
                    continue
                }
                if n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK) { break }
                if n < 0 && errno == EINTR { continue }
                self.readSource?.cancel()
                self.onExit?()
                break
            }
        }
        src.resume()
        readSource = src
    }

    func write(_ data: Data) {
        guard !data.isEmpty else { return }
        ioQueue.async { [weak self] in
            guard let self else { return }
            self.fdLock.lock()
            defer { self.fdLock.unlock() }
            let fd = self.masterFD
            guard fd >= 0 else { return }
            data.withUnsafeBytes { raw in
                guard let base = raw.baseAddress else { return }
                var sent = 0
                while sent < data.count {
                    let n = Darwin.write(fd, base.advanced(by: sent), data.count - sent)
                    if n > 0 { sent += n }
                    else if n < 0 && errno == EINTR { continue }
                    else if n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK) { usleep(1_000) }
                    else { break }
                }
            }
        }
    }

    func resize(cols: Int, rows: Int) {
        fdLock.lock()
        defer { fdLock.unlock() }
        guard masterFD >= 0 else { return }
        var ws = winsize(ws_row: UInt16(clamping: max(1, rows)), ws_col: UInt16(clamping: max(1, cols)), ws_xpixel: 0, ws_ypixel: 0)
        _ = ioctl(masterFD, TIOCSWINSZ, &ws)
    }

    func stop() {
        readSource?.cancel()
        fdLock.lock()
        let fd = masterFD
        masterFD = -1
        fdLock.unlock()
        let child = pid
        pid = 0
        if child > 0 {
            _ = kill(child, SIGHUP)
            DispatchQueue.global(qos: .utility).async { _ = waitpid(child, nil, 0) }
        }
        if fd >= 0 { close(fd) }
    }

    deinit { stop() }
}
