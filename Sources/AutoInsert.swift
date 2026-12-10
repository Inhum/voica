// Авто-вставка распознанного текста в активное приложение.
// Кладёт текст в буфер обмена и синтезирует Cmd+V, чтобы вставить его туда,
// где сейчас курсор (в стороннем приложении, которое было активно во время диктовки).
//
// Voica — фоновый меню-бар агент и не забирает фокус, поэтому в момент вставки
// активным остаётся приложение пользователя.
//
// Требует Accessibility — то же разрешение, что и глобальный хоткей: без него
// синтез нажатий клавиш в чужие приложения системой игнорируется.

import Cocoa
import Carbon.HIToolbox

final class AutoInsert {
    enum Notice { case notRestored, writeFailed, clipboardChanged, targetChanged }

    private static let logClipboardCapture = CommandLine.arguments.contains("--log-clipboard")

    struct Target {
        let pid: pid_t
        let bundleIdentifier: String?
    }

    struct Environment {
        let board: () -> any ClipboardBoard
        let capture: (Int, @escaping (ClipboardCapture) -> Void) -> Void
        let schedule: (DispatchTimeInterval, DispatchWorkItem) -> Void
        let foreground: () -> Target?
        let sendPaste: () -> Void
    }

    static let shared = AutoInsert(environment: Environment(
        board: { NSPasteboard.general },
        capture: { count, completion in
            let name = NSPasteboard.general.name
            DispatchQueue.global(qos: .userInitiated).async {
                let capture = ClipboardReader.capture(name: name, changeCount: count)
                if logClipboardCapture {
                    let status = capture.problem?.rawValue
                        ?? (capture.snapshot == nil ? ClipboardProblem.unavailable.rawValue : "success")
                    let elapsed = capture.readMilliseconds.map { String(format: "%.1f", $0) } ?? "unknown"
                    NSLog("Voica: clipboard capture status=%@ read_ms=%@", status, elapsed)
                }
                DispatchQueue.main.async { completion(capture) }
            }
        },
        schedule: { delay, work in DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work) },
        foreground: {
            NSWorkspace.shared.frontmostApplication.map {
                Target(pid: $0.processIdentifier, bundleIdentifier: $0.bundleIdentifier)
            }
        },
        sendPaste: sendCommandV
    ))

    private let environment: Environment

    init(environment: Environment) {
        self.environment = environment
    }

    private struct Request {
        let text: String
        let keepText: Bool
        let target: Target?
        let notify: (Notice) -> Void
    }

    private var waiting: [Request] = []
    private var delivering = false
    private var loan = ClipboardLoan()
    private var restore: (() -> Void)?

    /// Главный поток. Очередь держит буфер для получателя до конца окна чтения.
    func insert(_ text: String, keepInClipboard: Bool, notify: @escaping (Notice) -> Void) {
        waiting.append(Request(text: text, keepText: keepInClipboard, target: environment.foreground(), notify: notify))
        deliverNext()
    }

    private func deliverNext() {
        guard !delivering else { return }
        guard !waiting.isEmpty else {
            restoreLoan()
            return
        }
        let request = waiting.removeFirst()
        delivering = true
        // Даём системе обработать отпускание хоткея до записи буфера и отправки Cmd+V.
        environment.schedule(.milliseconds(50), DispatchWorkItem { [self] in
            guard targetIsForeground(request) else {
                skip(request, because: .targetChanged)
                return
            }
            let board = environment.board()
            let count = board.changeCount
            if request.keepText {
                paste(request, on: board, snapshot: nil, expected: count)
            } else if let original = loan.snapshot(at: count) {
                paste(request, on: board, snapshot: original, expected: count)
            } else {
                environment.capture(count) { [self] capture in
                    if capture.problem == .changed {
                        skip(request, because: .clipboardChanged)
                    } else {
                        paste(request, on: board, snapshot: capture.snapshot, expected: count)
                    }
                }
            }
        })
    }

    private func targetIsForeground(_ request: Request) -> Bool {
        guard let target = request.target else { return false }
        return environment.foreground()?.pid == target.pid
    }

    private func paste(_ request: Request, on board: any ClipboardBoard,
                       snapshot: ClipboardSnapshot?, expected: Int) {
        guard targetIsForeground(request) else {
            skip(request, because: .targetChanged)
            return
        }
        let temporary = snapshot != nil
        let options: NSPasteboard.ContentsOptions = temporary ? .currentHostOnly : []
        let write = ClipboardSnapshot.text(request.text, transient: temporary)
            .write(to: board, expecting: expected, options: options)
        switch write {
        case .changed:
            skip(request, because: .clipboardChanged)
        case .failed(let cleared):
            if let cleared {
                discardLoan()
                _ = snapshot?.write(to: board, expecting: cleared)
            } else {
                restoreLoan()
            }
            request.notify(.writeFailed)
            finishDelivery()
        case .written(let count):
            discardLoan()
            if let snapshot { rememberLoan(snapshot, count: count, request: request) }
            guard targetIsForeground(request) else {
                skip(request, because: .targetChanged)
                return
            }
            guard board.changeCount == count else {
                skip(request, because: .clipboardChanged)
                return
            }
            environment.sendPaste()
            // Даже при готовой второй фразе сначала даём получателю прочитать первую.
            let delay = ClipboardLoan.restoreDelay(for: request.target?.bundleIdentifier)
            environment.schedule(delay, DispatchWorkItem { [self] in finishDelivery() })
            if snapshot == nil, !request.keepText { request.notify(.notRestored) }
        }
    }

    private func skip(_ request: Request, because notice: Notice) {
        if notice == .clipboardChanged {
            discardLoan()
        } else {
            restoreLoan()
        }
        request.notify(notice)
        finishDelivery()
    }

    private func finishDelivery() {
        delivering = false
        deliverNext()
    }

    private func rememberLoan(_ snapshot: ClipboardSnapshot, count: Int, request: Request) {
        let id = loan.replace(with: snapshot, changeCount: count)
        restore = { [weak self] in
            guard let self else { return }
            let board = environment.board()
            guard let original = loan.takeForRestore(id: id, changeCount: board.changeCount) else { return }
            if case .failed(let cleared) = original.write(to: board, expecting: count) {
                switch ClipboardSnapshot.text(request.text, transient: false)
                    .write(to: board, expecting: cleared ?? count) {
                case .written: request.notify(.notRestored)
                case .failed: request.notify(.writeFailed)
                case .changed: break
                }
            }
        }
    }

    private func discardLoan() {
        restore = nil
        loan.cancel()
    }

    private func restoreLoan() {
        let work = restore
        restore = nil
        work?()
    }

    private static func sendCommandV() {
        let src = CGEventSource(stateID: .combinedSessionState)
        let vKey = CGKeyCode(kVK_ANSI_V)
        guard let keyDown = CGEvent(keyboardEventSource: src, virtualKey: vKey, keyDown: true),
              let keyUp   = CGEvent(keyboardEventSource: src, virtualKey: vKey, keyDown: false)
        else { return }
        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
    }
}
