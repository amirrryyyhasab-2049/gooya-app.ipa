import Foundation

/// بازگرداندن نیم‌فاصله (U+200C) در متن استخراج‌شده از PDF.
///
/// چرا لازم است: بعضی PDFها (مثلاً خروجی PDFsharp/SID) نیم‌فاصله را به‌صورت یک «فاصلهٔ صفر‌عرض» ذخیره می‌کنند
/// و PDFKit آن را کلاً دور می‌اندازد؛ نتیجه «میگویند» و «مهارتها» به‌جای «می‌گویند» و «مهارت‌ها» می‌شود.
/// اطلاعاتی برای بازیابی دقیق در PDFKit نیست، پس فقط قاعده‌های بسیار مطمئن اجرا می‌شود (دقت‌محور، نه پوشش‌محور):
///  ۱) «می/نمی» + ریشهٔ فعل (از فهرست بستهٔ ریشه‌ها) + شناسه  ←  می‌شود، نمی‌کند، می‌توان
///  ۲) «ها» بعد از حرف چسبان (کتاب‌ها، آن‌ها) و «های/هایی/…» فقط وقتی ریشه به «ه» یا «ی» ختم شود (شیوه‌های، توانایی‌های)
/// عمداً انجام نمی‌شود: «ه‌ای» (جامعه‌ای) و «مهارت‌های» چون با «Xهای» دیگر ابهام واقعی دارند.
/// اگر بخواهید کاملاً خاموش شود، PdfTextCleaner.restoreHalfSpaces را false کنید.
enum PersianHalfSpace {
    private static let zwnj = "\u{200C}"

    /// حروف فارسی که به حرف بعد از خود می‌چسبند
    private static let connecting: Set<Character> = Set("بپتثجچحخسشصضطظعغفقکكگلمنهیيئ")

    /// نشانه‌ها و رقم‌های دو سر واژه که کنار گذاشته می‌شوند
    private static let edgeScalars: Set<Unicode.Scalar> =
        Set("«»\"“”()[]{}،؛:.,؟?!-–—/\\0123456789۰۱۲۳۴۵۶۷۸۹".unicodeScalars)

    /// واژه‌هایی که به «ها» ختم می‌شوند ولی جمع نیستند
    private static let exceptions: Set<String> = [
        "تنها", "انتها", "ابتها", "رها", "فقها", "نها", "بها", "شها", "همتنها", "یکتنها"
    ]

    private static let suffixes = ["هایمان", "هایتان", "هایشان", "هایی", "هایم", "هایت", "هایش", "های", "ها"]

    private static let presentStems = [
        "گو", "کن", "شو", "ده", "رو", "آی", "آور", "باش", "توان", "خواه", "خور", "دان", "گیر", "بین", "بر", "بخش",
        "مان", "گذار", "نویس", "خوان", "ساز", "پرداز", "یاب", "پذیر", "فهم", "شناس", "گرد", "آموز", "رس", "ریز",
        "کوش", "پرس", "فرست", "پوش", "دار", "گذر", "زن", "کش", "خیز", "نشین", "نمای", "پیچ", "سپار", "انداز",
        "طلب", "سوز", "افزا", "کاه", "ستان", "افتد", "افت", "آفرین", "پندار", "انگار", "خند", "گری", "گوی",
        "بار", "ورز", "نما", "سنج", "شمار", "فروش", "خر", "کار", "گشا", "بند", "بافت"
    ]

    private static let pastStems = [
        "کرد", "شد", "گفت", "داد", "رفت", "آمد", "بود", "خواست", "دید", "گرفت", "برد", "ماند", "نوشت", "خواند",
        "ساخت", "یافت", "افتاد", "توانست", "دانست", "پرداخت", "آورد", "گذاشت", "کشید", "رسید", "شنید", "پرسید",
        "فهمید", "گشت", "ریخت", "زد", "خورد", "ایستاد", "نشست", "پذیرفت", "بخشید", "ترسید", "دوید", "پوشید",
        "داشت", "خواهد", "گذشت", "آموخت", "سوخت", "فروخت", "خرید", "بست", "شناخت", "نمود", "پنداشت", "انگاشت"
    ]

    /// ^(ن?می)( ریشهٔ‌حال+شناسه | توان | ریشهٔ‌گذشته+شناسه‌اختیاری )$
    private static let verbRegex: NSRegularExpression = {
        let present = presentStems.sorted { $0.count > $1.count }.joined(separator: "|")
        let past = pastStems.sorted { $0.count > $1.count }.joined(separator: "|")
        let pattern = "^(ن?می)((?:\(present))(?:م|ی|د|یم|ید|ند)|توان|(?:\(past))(?:م|ی|یم|ید|ند|))$"
        return try! NSRegularExpression(pattern: pattern)
    }()

    /// یک خط (که با فاصله به واژه‌ها شکسته می‌شود) را پردازش می‌کند
    static func restore(in line: String) -> String {
        guard line.contains("می") || line.contains("ها") else { return line }
        var result = ""
        result.reserveCapacity(line.utf8.count + 16)
        var first = true
        for token in line.split(separator: " ", omittingEmptySubsequences: false) {
            if !first { result.append(" ") }
            first = false
            result.append(fix(String(token)))
        }
        return result
    }

    private static func fix(_ token: String) -> String {
        let scalars = Array(token.unicodeScalars)
        var a = 0
        var b = scalars.count
        while a < b && edgeScalars.contains(scalars[a]) { a += 1 }
        while b > a && edgeScalars.contains(scalars[b - 1]) { b -= 1 }
        guard b - a >= 3 else { return token }
        let core = String(String.UnicodeScalarView(scalars[a..<b]))
        guard !core.unicodeScalars.contains("\u{200C}"), let fixed = fixCore(core) else { return token }
        let head = String(String.UnicodeScalarView(scalars[0..<a]))
        let tail = String(String.UnicodeScalarView(scalars[b..<scalars.count]))
        return head + fixed + tail
    }

    private static func fixCore(_ core: String) -> String? {
        if core.hasPrefix("می") || core.hasPrefix("نمی") {
            let ns = core as NSString
            let whole = NSRange(location: 0, length: ns.length)
            guard let m = verbRegex.firstMatch(in: core, options: [], range: whole), m.numberOfRanges == 3 else { return nil }
            return ns.substring(with: m.range(at: 1)) + zwnj + ns.substring(with: m.range(at: 2))
        }
        guard !exceptions.contains(core) else { return nil }
        for suffix in suffixes where core.hasSuffix(suffix) {
            let stem = String(core.dropLast(suffix.count))
            guard stem.count >= 2, let last = stem.last, connecting.contains(last) else { return nil }
            // «Xهای» با «X+ه+ای» (جامعه‌ای) ابهام دارد؛ فقط وقتی ریشه به ه یا ی ختم شود جمع حساب می‌شود
            if suffix.hasPrefix("های") && last != "ه" && last != "ی" { return nil }
            return stem + zwnj + suffix
        }
        return nil
    }
}
