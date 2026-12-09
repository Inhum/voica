// Настройки приложения (UserDefaults). UI для них — на этапе 4.

import Foundation

enum Prefs {
    static var selfTestDefaults: UserDefaults?
    private static var d: UserDefaults { selfTestDefaults ?? .standard }

    private enum Key {
        static let retentionDays = "retentionDays"
        static let storeAudio    = "storeAudio"
        static let pttKeyCode    = "pttKeyCode"
        static let dictationMode = "dictationMode"   // "ptt" | "toggle"
        static let outputMode    = "outputMode"      // "insert" | "window"
        static let keepTextInClipboard = "keepTextInClipboard"
        static let checkUpdates  = "checkUpdatesOnLaunch"
        static let lastUpdateCheck = "lastUpdateCheck"
        static let vocabulary    = "vocabulary"
        static let llmPostProcess = "llmPostProcess"
        static let sttEngine     = "sttEngine"       // "cloud" | "local"
        static let chatModel     = "chatModel"       // "auto" | конкретный id из живого списка
        static let resolvedChatModel = "resolvedChatModel"  // кэш последней резолвнутой конкретной модели
        static let sttModel      = "sttModel"        // облачная модель распознавания (whisper-*)
        static let sttLanguage   = "sttLanguage"     // "auto" | ISO-639-1 (ru/en/…) — только облако
        static let recordingHUD  = "recordingHUD"    // показывать плашку записи (иначе — пульс иконки)
        static let stripFillers  = "stripFillers"    // убирать «э-э-э», «ммм», «хмм» из текста
        static let fixQuotes     = "fixQuotes"       // чинить кавычки (ёлочки, непарные)
        static let fixTermsByRules = "fixTermsByRules" // исправлять термины правилами (§6.2)
        static let toggleDoubleTap = "toggleDoubleTap" // Toggle: старт двойным тапом (иначе одиночным)
        static let useSystemProxy = "useSystemProxy"   // ходить через системный прокси (§9.5)
        static let blockedChatModels = "blockedChatModels"      // модели, запрещённые организацией (403)
        static let blockedChatModelsKey = "blockedChatModelsKey" // отпечаток ключа, для которого он собран
    }

    /// Модели chat-completions, которые Groq снял с раздачи (404). Сохранённый выбор такой
    /// модели считаем протухшим → откатываем на «auto», чтобы приложение подобрало живую.
    private static let retiredChatModels: Set<String> = ["qwen/qwen3-32b", "llama-3.3-70b-versatile",
                                                        "qwen/qwen3.6-27b", "gemma2-9b-it"]

    /// Сколько дней хранить аудиозаписи. 0 = не удалять. По умолчанию 30.
    static var retentionDays: Int {
        get { d.object(forKey: Key.retentionDays) == nil ? 30 : d.integer(forKey: Key.retentionDays) }
        set { d.set(newValue, forKey: Key.retentionDays) }
    }

    /// Хранить ли аудио вообще. По умолчанию да.
    static var storeAudio: Bool {
        get { d.object(forKey: Key.storeAudio) == nil ? true : d.bool(forKey: Key.storeAudio) }
        set { d.set(newValue, forKey: Key.storeAudio) }
    }

    /// keyCode модификатора для PTT. По умолчанию правый Option (61).
    static var pttKeyCode: Int {
        get { d.object(forKey: Key.pttKeyCode) == nil ? 61 : d.integer(forKey: Key.pttKeyCode) }
        set { d.set(newValue, forKey: Key.pttKeyCode) }
    }

    /// Режим запуска диктовки. По умолчанию PTT.
    static var dictationMode: String {
        get { d.string(forKey: Key.dictationMode) ?? "ptt" }
        set { d.set(newValue, forKey: Key.dictationMode) }
    }

    /// Куда отправлять распознанный текст. По умолчанию — авто-вставка в активное поле.
    /// "window" — старое поведение: показать редактируемое окно результата.
    static var outputMode: String {
        get { d.string(forKey: Key.outputMode) ?? "insert" }
        set { d.set(newValue, forKey: Key.outputMode) }
    }

    static var keepTextInClipboard: Bool {
        get { d.object(forKey: Key.keepTextInClipboard) == nil ? true : d.bool(forKey: Key.keepTextInClipboard) }
        set { d.set(newValue, forKey: Key.keepTextInClipboard) }
    }

    /// Проверять ли обновления при запуске (анонимный запрос к GitHub). По умолчанию да.
    static var checkUpdatesOnLaunch: Bool {
        get { d.object(forKey: Key.checkUpdates) == nil ? true : d.bool(forKey: Key.checkUpdates) }
        set { d.set(newValue, forKey: Key.checkUpdates) }
    }

    /// Момент последней проверки обновлений (для троттлинга «раз в сутки»). nil — не проверяли.
    static var lastUpdateCheck: Date? {
        get { let t = d.double(forKey: Key.lastUpdateCheck); return t == 0 ? nil : Date(timeIntervalSince1970: t) }
        set { d.set(newValue?.timeIntervalSince1970 ?? 0, forKey: Key.lastUpdateCheck) }
    }

    /// Словарь терминов: строка, которую пользователь заносит в настройках. Подставляется
    /// в поле `prompt` Whisper, чтобы реже коверкались названия/жаргон/англицизмы. По умолчанию пусто.
    static var vocabulary: String {
        get { d.string(forKey: Key.vocabulary) ?? "" }
        set { d.set(newValue, forKey: Key.vocabulary) }
    }

    /// Исправлять ли термины из словаря через Groq LLM после распознавания.
    /// По умолчанию выкл: добавляет ~1–2 с задержки и один запрос к chat-модели.
    static var llmPostProcess: Bool {
        get { d.bool(forKey: Key.llmPostProcess) }
        set { d.set(newValue, forKey: Key.llmPostProcess) }
    }

    /// Движок распознавания: "cloud" (Groq) или "local" (GigaAM, офлайн). По умолчанию облако.
    static var sttEngine: String {
        get { d.string(forKey: Key.sttEngine) ?? "cloud" }
        set { d.set(newValue, forKey: Key.sttEngine) }
    }

    /// Выбор chat-модели для ИИ-исправления терминов. "auto" — приложение само берёт лучшую
    /// доступную из живого списка (`GET /v1/models`) по внутренней приоритет-цепочке; иначе —
    /// конкретный id, выбранный пользователем вручную. По умолчанию "auto".
    /// Миграция: сохранённая снятая с раздачи модель (напр. `qwen/qwen3-32b`) → "auto".
    static var chatModel: String {
        get {
            let v = d.string(forKey: Key.chatModel) ?? "auto"
            return retiredChatModels.contains(v) ? "auto" : v
        }
        set { d.set(newValue, forKey: Key.chatModel) }
    }

    /// Кэш последней резолвнутой конкретной модели (для режима "auto" и офлайн-старта).
    /// Обновляется при verify/само-исцелении. Сид — первая в приоритет-цепочке.
    static var resolvedChatModel: String {
        get {
            let v = d.string(forKey: Key.resolvedChatModel) ?? GroqClient.defaultChatModel
            return retiredChatModels.contains(v) ? GroqClient.defaultChatModel : v
        }
        set { d.set(newValue, forKey: Key.resolvedChatModel) }
    }

    /// Модели, на которых ключ пользователя получил 403: на платформе они есть, а организации
    /// не разрешены (`GET /v1/models` показывает раздачу, а не доступ ключа). Помеченные
    /// исключаются из авто-выбора, чтобы цепочка спускалась на следующее звено, а не упиралась.
    ///
    /// Список привязан к **отпечатку ключа**: у другой организации свои разрешения, наследовать
    /// чужие запреты нельзя. Пометка намеренно не вечная — её сбрасывает проверка в настройках,
    /// иначе разрешённая позже модель осталась бы в опале до переустановки.
    static func blockedChatModels(fingerprint: String) -> Set<String> {
        guard !fingerprint.isEmpty, d.string(forKey: Key.blockedChatModelsKey) == fingerprint else { return [] }
        return Set(d.stringArray(forKey: Key.blockedChatModels) ?? [])
    }

    static func markChatModelBlocked(_ id: String, fingerprint: String) {
        guard !fingerprint.isEmpty else { return }
        var set = blockedChatModels(fingerprint: fingerprint)
        set.insert(id)
        d.set(set.sorted(), forKey: Key.blockedChatModels)
        d.set(fingerprint, forKey: Key.blockedChatModelsKey)
    }

    static func clearBlockedChatModels() {
        d.removeObject(forKey: Key.blockedChatModels)
        d.removeObject(forKey: Key.blockedChatModelsKey)
    }

    /// Облачная модель распознавания (Groq Whisper). Только облако — локальный движок один
    /// (GigaAM). По умолчанию `whisper-large-v3-turbo` (быстрее). Валидные — `GroqClient.sttModels`.
    static var sttModel: String {
        get {
            let v = d.string(forKey: Key.sttModel) ?? GroqClient.defaultSTTModel
            return GroqClient.sttModels.contains(v) ? v : GroqClient.defaultSTTModel
        }
        set { d.set(newValue, forKey: Key.sttModel) }
    }

    /// Язык распознавания для облака: "auto" (Whisper определяет сам) или ISO-639-1 (ru/en).
    /// Форсирование помогает коротким фразам, где авто-детект ошибается. По умолчанию "auto".
    /// Локальный движок игнорирует (GigaAM — русский).
    static var sttLanguage: String {
        get { d.string(forKey: Key.sttLanguage) ?? "auto" }
        set { d.set(newValue, forKey: Key.sttLanguage) }
    }

    /// Показывать плавающую плашку записи (волна + отмена/стоп) внизу экрана. По умолчанию да.
    /// Если выкл — вместо плашки пульсирует иконка в менюбаре (старое поведение).
    static var recordingHUD: Bool {
        get { d.object(forKey: Key.recordingHUD) == nil ? true : d.bool(forKey: Key.recordingHUD) }
        set { d.set(newValue, forKey: Key.recordingHUD) }
    }

    /// Убирать слова-паразиты. По умолчанию ВКЛ: в диктовке они не нужны почти никогда.
    /// Настройка всё же есть — тому, кто расшифровывает интервью дословно, удаление навредит.
    static var stripFillers: Bool {
        get { d.object(forKey: Key.stripFillers) == nil ? true : d.bool(forKey: Key.stripFillers) }
        set { d.set(newValue, forKey: Key.stripFillers) }
    }

    /// Чинить кавычки: прямые → ёлочки, непарные убрать (§6.4). По умолчанию ВКЛ.
    /// Выключатель нужен на случай, если правило начнёт ошибаться: без него единственным
    /// способом его унять было бы обновление приложения.
    static var fixQuotes: Bool {
        get { d.object(forKey: Key.fixQuotes) == nil ? true : d.bool(forKey: Key.fixQuotes) }
        set { d.set(newValue, forKey: Key.fixQuotes) }
    }

    /// Исправлять термины из словаря правилами (§6.2). По умолчанию ВКЛ — это единственный
    /// механизм терминов, работающий без ключа и сети. Выключатель по той же причине, что
    /// у кавычек: правило подменяет слова, и должен быть способ его остановить.
    static var fixTermsByRules: Bool {
        get { d.object(forKey: Key.fixTermsByRules) == nil ? true : d.bool(forKey: Key.fixTermsByRules) }
        set { d.set(newValue, forKey: Key.fixTermsByRules) }
    }

    /// В режиме Toggle стартовать запись двойным тапом (одиночный — стоп). По умолчанию да —
    /// защита от случайного старта. Если выкл — старт одиночным тапом (как было).
    static var toggleDoubleTap: Bool {
        get { d.object(forKey: Key.toggleDoubleTap) == nil ? true : d.bool(forKey: Key.toggleDoubleTap) }
        set { d.set(newValue, forKey: Key.toggleDoubleTap) }
    }

    /// Использовать системный прокси (§9.5). По умолчанию ДА — это и так поведение
    /// `URLSession`, настройка нужна ради обратного: криво прописанный в системе прокси
    /// мешает не реже, чем помогает, и человеку нужен способ пойти напрямую.
    static var useSystemProxy: Bool {
        get { d.object(forKey: Key.useSystemProxy) == nil ? true : d.bool(forKey: Key.useSystemProxy) }
        set { d.set(newValue, forKey: Key.useSystemProxy) }
    }

    /// Сброс всех настроек к значениям по умолчанию (для Delete all data).
    static func reset() {
        [Key.retentionDays, Key.storeAudio, Key.pttKeyCode, Key.dictationMode, Key.outputMode, Key.keepTextInClipboard,
         Key.checkUpdates, Key.lastUpdateCheck, Key.vocabulary, Key.llmPostProcess, Key.sttEngine,
         Key.chatModel, Key.resolvedChatModel, Key.sttModel, Key.sttLanguage,
         Key.recordingHUD, Key.toggleDoubleTap, Key.stripFillers,
         Key.fixQuotes, Key.fixTermsByRules, Key.useSystemProxy]
            .forEach { d.removeObject(forKey: $0) }
    }
}
