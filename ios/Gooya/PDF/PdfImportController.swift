import SwiftUI
import UIKit

// MARK: - متن‌های ثابت

enum PdfStrings {
    static let soonMessage = "این قابلیت به‌زودی به گویا اضافه می‌شود. کمی صبر کنید تا تجربه‌ای تازه از مطالعه را با هم بسازیم!"
    static let cancelled = "عملیات لغو شد"
    static let progressTitle = "در حال آماده‌سازی متن شما..."
    static let successTitle = "چه زیبا، تمام شد!"
    static let successBody = "تمام واژه‌های PDF به گویا رسیدند. متن فایل با موفقیت استخراج شد و اکنون در استودیو گفتار منتظر صدای شماست."
    static let typeTitle = "نوع استخراج PDF"
    static let simpleTitle = "ساده"
    static let simpleDesc = "استخراج کامل متن واقعی همهٔ صفحه‌ها؛ تصویرها نادیده گرفته می‌شوند."
    static let advancedTitle = "پیشرفته"
    static let interactiveTitle = "تعاملی"
    static let soonBadge = "به‌زودی"
    static let errorTitle = "استخراج انجام نشد"
    static let errorNoText = "این PDF متن قابل‌استخراجی ندارد؛ احتمالاً اسکن یا تصویر است و در این نسخه تشخیص متن از تصویر (OCR) پشتیبانی نمی‌شود. لطفاً فایل PDF دیگری را امتحان کنید."
    static let errorEncrypted = "این فایل رمزگذاری یا محافظت شده و گویا نتوانست آن را باز کند. لطفاً فایل PDF دیگری را امتحان کنید."
    static let errorMemory = "حافظهٔ دستگاه برای پردازش این فایل کافی نبود. لطفاً فایل کوچک‌تری را امتحان کنید."
    static let errorBody = "متأسفیم، متن این فایل وارد گویا نشد. لطفاً فایل PDF دیگری را امتحان کنید."
    static let largeMessage = "این فایل بیش از ۱۰۰ هزار واژه دارد و انتقال آن ممکن است کمی زمان ببرد. آیا مایلید تمام متن فایل وارد استودیو گفتار شود؟"
    static let largeYes = "بله، تمام متن را منتقل کن"
    static let largeNo = "فعلاً نه"
    static let replaceTitle = "جایگزینی متن فعلی؟"
    static let replaceMessage = "در استودیو گفتار متنی وجود دارد. اگر ادامه دهید، متن PDF جای آن را می‌گیرد."
    static let replaceYes = "جایگزین کن"
    static let replaceNo = "متن فعلی بماند"
}

extension PdfImportError {
    /// متن پنجرهٔ خطا؛ مثل اندروید فقط سه حالت پیام اختصاصی دارند و بقیه پیام عمومی
    var userMessage: String {
        switch self {
        case .noText: return PdfStrings.errorNoText
        case .encrypted: return PdfStrings.errorEncrypted
        case .outOfMemory: return PdfStrings.errorMemory
        default: return PdfStrings.errorBody
        }
    }
}

extension String {
    /// خالی یا فقط فاصله/خط‌جدید (بدون ساختن نسخهٔ کپی؛ با اولین نویسهٔ واقعی متوقف می‌شود)
    var isBlankText: Bool {
        unicodeScalars.allSatisfy { CharacterSet.whitespacesAndNewlines.contains($0) }
    }
}

// MARK: - کنترل‌گر جریان وارد کردن PDF

/// مسیر کار: انتخاب فایل ← پنجرهٔ نوع ← استخراج پس‌زمینه با پیشرفت واقعی ← (تأیید) ← انتقال یک‌باره به ویرایشگر ← پیام.
/// هر عملیات یک شناسهٔ نشست دارد؛ نتیجهٔ نشست‌های لغوشده یا قدیمی هرگز اعمال نمی‌شود.
@MainActor
final class PdfImportController: ObservableObject {

    enum Phase: Equatable {
        case idle
        case chooseType
        case extracting
        case confirmLarge
        case confirmReplace
        case success
        case failure(PdfImportError)
    }

    struct Progress: Equatable {
        var done = 0
        var total = 0
        var fraction: Double { total > 0 ? Double(done) / Double(total) : 0 }
    }

    static let largeWordLimit = 100_000
    /// عیب‌یابی موقت: با true بودن، دریافت یا لغو انتخاب فایل با یک پیام کوتاه نشان داده می‌شود
    /// (برای تست روی شبیه‌ساز راه دور که دسترسی به فایل Log سخت است). پس از رفع مشکل false کنید.
    static let diagnosticToasts = false

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var progress = Progress()
    @Published private(set) var extractionComplete = false
    private let picker = PdfPickerPresenter()
    private var isPickerOpen = false

    // ارتباط با استودیو (با detach() آزاد می‌شود تا چرخهٔ نگه‌داری نماند)
    private var currentText: () -> String = { "" }
    private var applyText: (String) -> Bool = { _ in false }
    private var toast: (String, Double) -> Void = { _, _ in }

    private var access: PdfFileAccess?
    private var session: UUID?
    private var task: Task<Void, Never>?
    private var autoCloseTask: Task<Void, Never>?
    private var pending: PdfTextExtractor.Output?
    private var memoryObserver: NSObjectProtocol?

    deinit { task?.cancel() }

    // MARK: اتصال به استودیو

    func bind(currentText: @escaping () -> String,
              apply: @escaping (String) -> Bool,
              toast: @escaping (String, Double) -> Void) {
        self.currentText = currentText
        self.applyText = apply
        self.toast = toast
    }

    /// هنگام بسته شدن صفحه: هر عملیات جاری بی‌صدا لغو و منابع آزاد می‌شود
    func detach() {
        abortSilently()
        currentText = { "" }
        applyText = { _ in false }
        toast = { _, _ in }
    }

    // MARK: انتخاب فایل

    func beginPicking() {
        guard phase == .idle, !isPickerOpen else { return }   // جلوگیری از اجرای هم‌زمان
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        isPickerOpen = true
        let shown = picker.present(onPick: { [weak self] url in self?.picked(url) },
                                   onCancel: { [weak self] in self?.pickerCancelled() })
        DebugLog.write(shown ? "pdf: picker shown" : "pdf: picker could not be shown")
        if !shown { isPickerOpen = false; fail(.unknown) }
    }

    func pickerCancelled() {
        isPickerOpen = false    // هیچ تغییری در متن یا وضعیت صفحه
        DebugLog.write("pdf: picker cancelled")
        if Self.diagnosticToasts { toast("انتخاب فایل لغو شد", 2.5) }
    }

    func picked(_ url: URL) {
        isPickerOpen = false
        DebugLog.write("pdf: file picked")
        if Self.diagnosticToasts { toast("فایل PDF دریافت شد", 2.5) }
        guard phase == .idle else {
            DebugLog.write("pdf: picked ignored, phase not idle")
            return
        }
        teardown()
        access = PdfFileAccess(url: url)
        phase = .chooseType
        DebugLog.write("pdf: phase chooseType")
    }

    // MARK: پنجرهٔ نوع

    func closeTypeDialog() {
        guard phase == .chooseType else { return }
        teardown()
        phase = .idle
    }

    func chooseComingSoon() {
        toast(PdfStrings.soonMessage, 5)
    }

    func chooseSimple() {
        guard phase == .chooseType, let url = access?.url else { return }
        DebugLog.write("pdf: extraction started")
        let sid = UUID()
        session = sid
        progress = Progress()
        extractionComplete = false
        phase = .extracting
        observeMemory(sid)

        let reporter: @Sendable (Int, Int) -> Void = { [weak self] done, total in
            Task { @MainActor in self?.report(sid, done: done, total: total) }
        }
        task = Task.detached(priority: .userInitiated) { [weak self] in
            let outcome: Result<PdfTextExtractor.Output, PdfImportError>
            do {
                outcome = .success(try PdfTextExtractor.extract(from: url, progress: reporter))
            } catch let error as PdfImportError {
                outcome = .failure(error)
            } catch {
                outcome = .failure(.unknown)
            }
            await self?.finished(sid, outcome)
        }
    }

    // MARK: لغو

    /// لغو واقعی توسط کاربر (دکمهٔ انصراف یا ×)
    func cancel() {
        guard phase == .extracting else { return }
        teardown()
        phase = .idle
        toast(PdfStrings.cancelled, 2.2)
    }

    private func abortSilently() {
        isPickerOpen = false
        teardown()
        phase = .idle
    }

    /// آزادسازی کامل: نشست باطل، Task لغو، دسترسی فایل و متن موقت آزاد
    private func teardown() {
        session = nil
        task?.cancel()
        task = nil
        autoCloseTask?.cancel()
        autoCloseTask = nil
        stopObservingMemory()
        access?.release()
        access = nil
        pending = nil
        progress = Progress()
        extractionComplete = false
    }

    // MARK: نتیجهٔ استخراج

    private func report(_ sid: UUID, done: Int, total: Int) {
        guard session == sid, phase == .extracting else { return }
        if total == progress.total && done <= progress.done { return }   // ترتیب برعکس رویدادها
        progress = Progress(done: done, total: total)
    }

    private func finished(_ sid: UUID, _ outcome: Result<PdfTextExtractor.Output, PdfImportError>) {
        guard session == sid, phase == .extracting else { return }   // لغوشده یا قدیمی
        task = nil
        stopObservingMemory()
        switch outcome {
        case .failure(let error):
            if error == .cancelled {
                teardown()
                phase = .idle
            } else {
                fail(error)
            }
        case .success(let output):
            progress = Progress(done: output.pageCount, total: output.pageCount)
            extractionComplete = true
            pending = output
            DebugLog.write("pdf: extracted pages=\(output.pageCount) words=\(output.wordCount)")
            // لحظه‌ای ۱۰۰٪ واقعی دیده می‌شود، بعد مرحلهٔ بعد
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 350_000_000)
                guard let self = self, self.session == sid, self.phase == .extracting else { return }
                self.afterExtraction()
            }
        }
    }

    private func fail(_ error: PdfImportError) {
        DebugLog.write("pdf: failed \(error.logName)")
        teardown()
        phase = .failure(error)
    }

    // MARK: انتقال به ویرایشگر

    private func afterExtraction() {
        guard let output = pending else { return }
        if output.wordCount > Self.largeWordLimit {
            phase = .confirmLarge
        } else {
            checkEditorThenCommit()
        }
    }

    func answerLarge(accept: Bool) {
        guard phase == .confirmLarge else { return }
        if accept {
            checkEditorThenCommit()
        } else {
            teardown()      // هیچ متنی منتقل نمی‌شود؛ محتوای قبلی دست‌نخورده
            phase = .idle
        }
    }

    /// متن ویرایشگر دوباره بررسی می‌شود؛ اگر کاربر در این فاصله چیزی نوشته، بدون اجازه جایگزین نمی‌شود
    private func checkEditorThenCommit() {
        if currentText().isBlankText {
            commit()
        } else {
            phase = .confirmReplace
        }
    }

    func answerReplace(accept: Bool) {
        guard phase == .confirmReplace else { return }
        if accept {
            commit()
        } else {
            teardown()
            phase = .idle
        }
    }

    private func commit() {
        guard let output = pending else { fail(.unknown); return }
        guard applyText(output.text) else { fail(.transferFailed); return }
        DebugLog.write("pdf: transferred words=\(output.wordCount)")
        teardown()      // متن موقت و دسترسی فایل آزاد می‌شوند
        phase = .success
        autoCloseTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 2_800_000_000)
            guard !Task.isCancelled, let self = self, self.phase == .success else { return }
            self.phase = .idle
        }
    }

    func dismissSuccess() {
        guard phase == .success else { return }
        autoCloseTask?.cancel()
        autoCloseTask = nil
        phase = .idle
    }

    func dismissFailure() {
        guard case .failure = phase else { return }
        phase = .idle
    }

    // MARK: کمبود حافظه

    private func observeMemory(_ sid: UUID) {
        stopObservingMemory()
        memoryObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.memoryWarning(sid) }
        }
    }

    private func stopObservingMemory() {
        if let observer = memoryObserver {
            NotificationCenter.default.removeObserver(observer)
            memoryObserver = nil
        }
    }

    private func memoryWarning(_ sid: UUID) {
        guard session == sid, phase == .extracting else { return }
        fail(.outOfMemory)
    }
}
