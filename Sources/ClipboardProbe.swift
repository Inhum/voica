import AppKit

enum ClipboardProbe {
    static func run(arguments: [String]) -> Int32 {
        switch arguments {
        case []:
            let board = NSPasteboard.general
            return roundTrip(from: board) == nil ? 1 : 0
        case ["--fixtures"]:
            return fixtures() ? 0 : 1
        default:
            print("Usage: Voica --probe-clipboard [--fixtures]")
            return 2
        }
    }

    private final class CaptureResult {
        var value: ClipboardCapture?
    }

    private final class WorkerExit {
        var status: Int32?
    }

    private static func capture(_ board: NSPasteboard, changeCount: Int,
                                onFixtureWorkerReaped: ((Int32) -> Void)? = nil) -> ClipboardCapture {
        let result = CaptureResult()
        let name = board.name
        DispatchQueue.global(qos: .userInitiated).async {
            let capture = ClipboardReader.capture(name: name, changeCount: changeCount,
                                                  onFixtureWorkerReaped: onFixtureWorkerReaped)
            DispatchQueue.main.async { result.value = capture }
        }
        // Этот CLI может быть и владельцем тестового буфера. Пока дочерний процесс читает,
        // обслуживаем обращения AppKit к владельцу, как это делает обычное приложение.
        while true {
            if let capture = result.value { return capture }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.01))
        }
    }

    private static func roundTrip(from source: NSPasteboard) -> ClipboardSnapshot? {
        let captured = capture(source, changeCount: source.changeCount)
        report(captured)
        guard let snapshot = captured.snapshot else { return nil }

        // Даже при чтении общего буфера пробный возврат идёт в отдельный именованный буфер.
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        guard case .written(let count) = ClipboardSnapshot.text("Voica probe", transient: true).write(to: board),
              case .written(let restoredCount) = snapshot.write(to: board, expecting: count) else {
            print("Round-trip write failed")
            return nil
        }
        let restored = capture(board, changeCount: restoredCount)
        let same = restored.snapshot == snapshot
        print("Byte-for-byte round trip: \(same ? "yes" : "no")")
        if !same { report(restored) }
        return same ? snapshot : nil
    }

    // AppKit может добавить альтернативное представление, например UTF-16 к строке.
    // Проверяем исходные тестовые форматы, затем сравниваем снимки уже со всеми представлениями.
    private static func containsFixture(_ fixture: ClipboardSnapshot, in snapshot: ClipboardSnapshot) -> Bool {
        guard fixture.items.count == snapshot.items.count else { return false }
        return zip(fixture.items, snapshot.items).allSatisfy { expected, actual in
            expected.allSatisfy(actual.contains)
        }
    }

    private static func report(_ capture: ClipboardCapture) {
        for (index, types) in capture.types.enumerated() {
            print("Item \(index + 1)")
            for type in types {
                let name = String(reflecting: type)
                if let format = capture.snapshot?.items[index].first(where: { $0.type == type }) {
                    print("  \(name): \(format.data.count) bytes")
                } else {
                    print("  \(name)\(type == capture.failedType ? " (failed)" : "")")
                }
            }
        }
        if let elapsed = capture.readMilliseconds {
            print(String(format: "Read: %.1f ms", elapsed))
        }
        let bytes = capture.snapshot?.items.joined().reduce(0) { $0 + $1.data.count } ?? 0
        print(capture.problem.map { "Snapshot unavailable: \($0.rawValue)" } ?? "Snapshot: \(bytes) bytes")
    }

    private static func fixtures() -> Bool {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }

        guard let png = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGMwaDgAAAJUAXHIMWMAAAAAAElFTkSuQmCC")
        else { return false }
        let snapshot = ClipboardSnapshot(items: [
            [.init(type: "public.utf8-plain-text", data: Data("clipboard fixture".utf8)),
             .init(type: "public.rtf", data: Data(#"{\rtf1\ansi \b clipboard fixture}"#.utf8)),
             .init(type: ClipboardSnapshot.concealedType, data: Data()),
             .init(type: ClipboardSnapshot.transientType, data: Data())],
            [.init(type: "public.png", data: png)],
            [.init(type: "public.file-url", data: Data("file:///tmp/voica-fixture-a.txt".utf8))],
            [.init(type: "public.file-url", data: Data("file:///tmp/voica-fixture-b.txt".utf8))],
        ])

        guard case .written(let fixtureCount) = snapshot.write(to: board) else {
            print("Could not write to the named fixture pasteboard")
            return false
        }
        guard let baseline = roundTrip(from: board), containsFixture(snapshot, in: baseline) else { return false }

        var loan = ClipboardLoan()
        guard case .written(let firstCount) = ClipboardSnapshot.text("First", transient: true)
            .write(to: board, expecting: fixtureCount) else { return false }
        let first = loan.replace(with: baseline, changeCount: firstCount)
        guard let inherited = loan.snapshot(at: board.changeCount),
              case .written(let secondCount) = ClipboardSnapshot.text("Second", transient: true)
                .write(to: board, expecting: firstCount) else { return false }
        let second = loan.replace(with: inherited, changeCount: secondCount)
        guard loan.takeForRestore(id: first, changeCount: board.changeCount) == nil,
              let original = loan.takeForRestore(id: second, changeCount: board.changeCount),
              case .written(let afterSecond) = original.write(to: board, expecting: secondCount),
              capture(board, changeCount: afterSecond).snapshot == baseline else {
            print("Two dictations restored the original: no")
            return false
        }
        print("Two dictations restored the original: yes")

        let changed = ClipboardSnapshot.text("a newer copy", transient: false)
        guard case .written(let changedCount) = changed.write(to: board),
              case .changed = baseline.write(to: board, expecting: afterSecond),
              let newer = capture(board, changeCount: changedCount).snapshot,
              containsFixture(changed, in: newer) else {
            print("Newer copy survived: no")
            return false
        }
        print("Newer copy survived: yes")

        guard case .written = ClipboardSnapshot(items: []).write(to: board),
              roundTrip(from: board) == ClipboardSnapshot(items: []) else { return false }

        // Провайдер держит формат дольше бюджета. Он работает лишь с этим именованным буфером.
        let provider = SlowProvider()
        let item = NSPasteboardItem()
        guard item.setDataProvider(provider, forTypes: [.string]) else { return false }
        board.clearContents()
        guard board.writeObjects([item]) else { return false }
        let workerExit = WorkerExit()
        let slow = capture(board, changeCount: board.changeCount) { status in
            DispatchQueue.main.async { workerExit.status = status }
        }
        report(slow)
        guard slow.problem == .readTimeout, slow.snapshot == nil else { return false }
        let deadline = DispatchTime.now() + .seconds(2)
        while workerExit.status == nil, DispatchTime.now() < deadline {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.01))
        }
        // Для завершения SIGKILL сырой статус waitpid равен номеру сигнала.
        let reaped = workerExit.status == SIGKILL
        print("Worker ignored SIGTERM and was reaped after SIGKILL: \(reaped ? "yes" : "no")")
        return reaped
    }

    private final class SlowProvider: NSObject, NSPasteboardItemDataProvider {
        func pasteboard(_ pasteboard: NSPasteboard?, item: NSPasteboardItem,
                        provideDataForType type: NSPasteboard.PasteboardType) {
            Thread.sleep(forTimeInterval: 2)
            item.setString("delayed fixture", forType: type)
        }
    }
}
