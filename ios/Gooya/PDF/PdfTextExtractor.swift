import Foundation
import PDFKit

// MARK: - خطاهای وارد کردن PDF

/// دلیل شکست؛ فقط برای تصمیم‌گیری و نمایش پیام ساده به کاربر (جزئیات فنی به کاربر نشان داده نمی‌شود)
enum PdfImportError: Error, Equatable {
    case cancelled
    case accessLost        // از دست رفتن یا ناممکن بودن دسترسی به فایل
    case unreadable        // فایل خراب، ناقص یا غیرقابل‌خواندن
    case encrypted         // رمزگذاری‌شده یا محافظت‌شده
    case noPages           // بدون صفحه
    case noText            // اسکن‌شده / بدون لایهٔ متنی
    case pageFailed        // خطا در پردازش یک صفحه
    case outOfMemory       // کمبود حافظه
    case transferFailed    // خطا در انتقال متن به ویرایشگر
    case unknown

    /// توضیح کوتاه و قابل‌فهم زیر پیام اصلی؛ nil یعنی فقط پیام استاندارد
    var friendlyReason: String? {
        switch self {
        case .unreadable, .noPages, .pageFailed: return "فایل خراب یا ناقص به نظر می‌رسد."
        case .encrypted: return "این فایل رمزگذاری یا محافظت شده است."
        case .noText: return "به نظر می‌رسد این فایل متن قابل‌خواندن ندارد (مثلاً اسکن یا تصویر است)."
        case .accessLost: return "دسترسی به فایل ممکن نشد."
        case .outOfMemory: return "حافظهٔ دستگاه برای این فایل کافی نبود."
        case .cancelled, .transferFailed, .unknown: return nil
        }
    }

    /// نام کوتاه برای Log (بدون هیچ اطلاعات شخصی)
    var logName: String {
        switch self {
        case .cancelled: return "cancelled"
        case .accessLost: return "accessLost"
        case .unreadable: return "unreadable"
        case .encrypted: return "encrypted"
        case .noPages: return "noPages"
        case .noText: return "noText"
        case .pageFailed: return "pageFailed"
        case .outOfMemory: return "outOfMemory"
        case .transferFailed: return "transferFailed"
        case .unknown: return "unknown"
        }
    }
}

// MARK: - دسترسی امن به فایل انتخاب‌شده

/// دسترسی Security-Scoped به فایل PDF؛ تا زمانی که نگه داشته شود معتبر است و با release() (یا از بین رفتن) آزاد می‌شود.
/// فایل اصلی کاربر هرگز تغییر نمی‌کند، کپی نمی‌شود و حذف نمی‌شود.
final class PdfFileAccess {
    let url: URL
    private var started: Bool
    /// فقط وقتی فایل یک «کپی موقت» داخل پوشهٔ tmp خود برنامه باشد true است؛ فایل اصلی کاربر هرگز حذف نمی‌شود
    private var ownsTempCopy: Bool
    private let lock = NSLock()

    init(url: URL) {
        self.url = url
        self.started = url.startAccessingSecurityScopedResource()
        let tmp = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().path
        self.ownsTempCopy = url.resolvingSymlinksInPath().path.hasPrefix(tmp)
    }

    func release() {
        lock.lock()
        defer { lock.unlock() }
        if started {
            url.stopAccessingSecurityScopedResource()
            started = false
        }
        if ownsTempCopy {
            try? FileManager.default.removeItem(at: url)
            ownsTempCopy = false
        }
    }

    deinit { release() }
}

// MARK: - پاک‌سازی و یکپارچه‌سازی متن (بدون حذف یا خلاصه‌کردن واژه‌ها)

struct PdfPageChunk {
    let text: String
    /// آخرین خط صفحه وسط یک جمله/پاراگراف شکسته شده و در صفحهٔ بعد ادامه دارد
    let endsOpen: Bool
}

enum PdfTextCleaner {
    /// PDF هر خط دیداری را با «\n» جدا می‌کند. گویا هر «\n» را پایان خط/بیت شعر با مکث می‌خواند؛
    /// اگر خط‌های شکسته‌شدهٔ یک پاراگراف به‌هم نچسبند، خواندن وسط جمله قطع می‌شود.
    /// true: خط‌های بلند که به نشانهٔ پایان جمله نرسیده‌اند به خط بعدی وصل می‌شوند (فقط فاصله و خط‌جدید تغییر می‌کند،
    /// هیچ واژه‌ای حذف یا عوض نمی‌شود). برای دریافت دقیق خط‌های PDF مقدار را false کنید.
    static let joinWrappedLines = true

    /// بعضی PDFها نیم‌فاصله را ذخیره نمی‌کنند یا PDFKit آن را می‌اندازد (میگویند / مهارتها).
    /// true: فقط قاعده‌های بسیار مطمئن اجرا می‌شود (می‌/نمی‌ + فعل، «ها» بعد از حرف چسبان)؛ جزئیات در PersianHalfSpace.swift
    static let restoreHalfSpaces = true

    // MARK: نویسه‌ها

    /// یکسان‌سازی نویسه‌ها: خط‌جدیدها، فاصله‌ها، نویسه‌های نامرئی جهت‌دهی، و فرم‌های نمایشی عربی/فارسی.
    /// نیم‌فاصله (U+200C) و U+200D عمداً حفظ می‌شوند.
    /// U+FFFC (نویسهٔ «شیء» که PDFKit گاهی آخر خط‌های ترازشده می‌گذارد و به شکل جعبهٔ OBJ دیده می‌شود) حذف می‌شود.
    static func normalizeScalars(_ raw: String) -> String {
        var out = String.UnicodeScalarView()
        var prevCR = false
        var presentationCache: [UInt32: String.UnicodeScalarView] = [:]
        for s in raw.unicodeScalars {
            let v = s.value
            if v == 0x0A && prevCR { prevCR = false; continue }   // CRLF یک خط‌جدید است
            prevCR = (v == 0x0D)
            switch v {
            case 0x0A, 0x0D, 0x0B, 0x0C, 0x85, 0x2028, 0x2029:
                out.append("\n")
            case 0x09, 0xA0, 0x2000...0x200A, 0x202F, 0x205F, 0x3000:
                out.append(" ")
            case 0x00...0x08, 0x0E...0x1F, 0x7F, 0xAD, 0x200B, 0x200E, 0x200F, 0x061C,
                 0x202A...0x202E, 0x2066...0x2069, 0x2060, 0xFEFF, 0xFFFC, 0xFFFE, 0xFFFF:
                continue
            case 0xFB50...0xFDFF, 0xFE70...0xFEFE:
                // PDFهای فارسی اغلب حروف را به شکل «فرم نمایشی» نگه می‌دارند؛ به حرف پایه تبدیل می‌شود
                if let cached = presentationCache[v] {
                    out.append(contentsOf: cached)
                } else {
                    let mapped = String(s).precomposedStringWithCompatibilityMapping.unicodeScalars
                    presentationCache[v] = mapped
                    out.append(contentsOf: mapped)
                }
            default:
                out.append(s)
            }
        }
        return String(out)
    }

    /// فاصله‌های پشت‌سرهم را یکی می‌کند و دو سر خط را می‌برد
    private static func tidyLine(_ line: Substring) -> String {
        var out = String.UnicodeScalarView()
        var lastWasSpace = true   // فاصله‌های ابتدای خط نادیده گرفته می‌شوند
        for s in line.unicodeScalars {
            if s == " " {
                if !lastWasSpace { out.append(" ") }
                lastWasSpace = true
            } else {
                out.append(s)
                lastWasSpace = false
            }
        }
        if out.last == " " { out.removeLast() }
        return String(out)
    }

    // MARK: ساختار خط‌ها

    private static let closers: Set<UInt32> = [0xBB, 0x201D, 0x2019, 0x22, 0x27, 0x29, 0x5D, 0x7D, 0x203A, 0x201F, 0x201E]
    private static let terminals: Set<UInt32> = [0x2E, 0x21, 0x3F, 0x061F, 0x2026, 0x061B, 0x3B, 0x3A, 0x06D4]

    /// آیا خط با نشانهٔ پایان جمله تمام می‌شود؟ (. ! ? ؟ … ؛ ; : ۔ — احتمالاً با نقل‌قول یا پرانتز بسته)
    private static func endsWithTerminal(_ line: String) -> Bool {
        for s in line.unicodeScalars.reversed() {
            if closers.contains(s.value) || s == " " { continue }
            return terminals.contains(s.value)
        }
        return false
    }

    /// خطی که «وسط جمله شکسته شده» به نظر می‌رسد: بلند (نزدیک عرض صفحه) و بدون نشانهٔ پایان جمله
    private static func isOpenWrapped(_ line: String, maxLen: Int) -> Bool {
        guard maxLen >= 30, !line.isEmpty else { return false }
        let threshold = max(30, Int(Double(maxLen) * 0.6))
        return line.utf16.count >= threshold && !endsWithTerminal(line)
    }

    /// متن خام یک صفحه ← متن پاک‌سازی‌شده
    static func cleanPage(_ raw: String) -> PdfPageChunk {
        let normalized = normalizeScalars(raw)
        var lines: [String] = []
        var maxLen = 0
        for sub in normalized.split(separator: "\n", omittingEmptySubsequences: false) {
            let tidy = tidyLine(sub)
            let line = restoreHalfSpaces ? PersianHalfSpace.restore(in: tidy) : tidy
            lines.append(line)
            maxLen = max(maxLen, line.utf16.count)
        }

        var paragraphs: [String] = []   // «» = خط خالی (جداکنندهٔ پاراگراف)
        var current = ""
        var lastNonEmpty = ""

        func flush() {
            if !current.isEmpty {
                paragraphs.append(current)
                current = ""
            }
        }

        for i in 0..<lines.count {
            let line = lines[i]
            if line.isEmpty {
                flush()
                if let last = paragraphs.last, !last.isEmpty { paragraphs.append("") }
                continue
            }
            lastNonEmpty = line
            current = current.isEmpty ? line : current + " " + line
            let nextHasText = (i + 1 < lines.count) && !lines[i + 1].isEmpty
            let joinNext = joinWrappedLines && nextHasText && isOpenWrapped(line, maxLen: maxLen)
            if !joinNext { flush() }
        }
        flush()
        while paragraphs.last == "" { paragraphs.removeLast() }

        let text = paragraphs.joined(separator: "\n")
        let open = joinWrappedLines && !lastNonEmpty.isEmpty && isOpenWrapped(lastNonEmpty, maxLen: maxLen)
        return PdfPageChunk(text: text, endsOpen: open)
    }

    /// چسباندن صفحه‌ها به ترتیب؛ صفحهٔ خالی (تصویر) فقط رد می‌شود
    static func merge(_ chunks: [PdfPageChunk]) -> String {
        var out = ""
        var total = 0
        for c in chunks { total += c.text.utf8.count + 2 }
        out.reserveCapacity(total)
        var first = true
        var prevOpen = false
        for c in chunks where !c.text.isEmpty {
            if !first { out += prevOpen ? " " : "\n\n" }
            out += c.text
            prevOpen = c.endsOpen
            first = false
        }
        return out
    }
}

// MARK: - موتور استخراج (PDFKit، روی خود دستگاه)

enum PdfTextExtractor {
    struct Output {
        let text: String
        let pageCount: Int
        let wordCount: Int
    }

    /// استخراج همهٔ صفحه‌ها (همگام؛ باید روی نخ پس‌زمینه و داخل یک Task اجرا شود تا قابل لغو باشد).
    /// progress فقط با صفحه‌های واقعاً پردازش‌شده صدا زده می‌شود.
    static func extract(from url: URL,
                        progress: @escaping @Sendable (_ done: Int, _ total: Int) -> Void) throws -> Output {
        try checkCancelled()
        let document = try openDocument(at: url)

        if document.isLocked {
            // بسیاری از PDFها فقط «رمز مالک» دارند و با رمز خالی باز می‌شوند
            if !document.unlock(withPassword: "") { throw PdfImportError.encrypted }
        }

        let total = document.pageCount
        guard total > 0 else { throw PdfImportError.noPages }
        progress(0, total)

        var chunks: [PdfPageChunk] = []
        chunks.reserveCapacity(total)
        var lastReport = CFAbsoluteTimeGetCurrent()

        for index in 0..<total {
            try checkCancelled()
            try autoreleasepool {
                guard let page = document.page(at: index) else { throw PdfImportError.pageFailed }
                chunks.append(PdfTextCleaner.cleanPage(page.string ?? ""))
            }
            let done = index + 1
            let now = CFAbsoluteTimeGetCurrent()
            if done == total || now - lastReport >= 0.05 {
                lastReport = now
                progress(done, total)
            }
        }

        try checkCancelled()
        let text = PdfTextCleaner.merge(chunks)
        chunks.removeAll()

        try checkCancelled()
        let words = Segmenter.countWords(text)
        guard words > 0 else {
            // فایل محافظت‌شده ممکن است متن را ندهد؛ اسکن‌شده هم لایهٔ متنی ندارد
            throw document.isEncrypted ? PdfImportError.encrypted : PdfImportError.noText
        }
        return Output(text: text, pageCount: total, wordCount: words)
    }

    private static func checkCancelled() throws {
        if Task.isCancelled { throw PdfImportError.cancelled }
    }

    /// باز کردن فایل با NSFileCoordinator (برای فایل‌های iCloud که هنوز دانلود نشده‌اند، دانلود را هم انجام می‌دهد)
    private static func openDocument(at url: URL) throws -> PDFDocument {
        var coordinationError: NSError?
        var document: PDFDocument?
        NSFileCoordinator(filePresenter: nil).coordinate(readingItemAt: url, options: [.withoutChanges],
                                                         error: &coordinationError) { readURL in
            document = PDFDocument(url: readURL)
        }
        if coordinationError != nil { throw PdfImportError.accessLost }
        guard let doc = document else {
            throw FileManager.default.fileExists(atPath: url.path) ? PdfImportError.unreadable : PdfImportError.accessLost
        }
        return doc
    }
}
