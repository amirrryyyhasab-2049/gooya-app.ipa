import SwiftUI
import UIKit
import UniformTypeIdentifiers

// MARK: - رنگ‌های ثابت قابلیت PDF (نیلی و بنفش؛ در هر دو تم یکسان)

private extension Color {
    static let pdfIndigo = Color(fixedHex: 0x6366F1)
    static let pdfViolet = Color(fixedHex: 0x8B5CF6)
}

private let pdfGradient = LinearGradient(colors: [.pdfIndigo, .pdfViolet],
                                         startPoint: .topLeading, endPoint: .bottomTrailing)

// MARK: - آیکون PDF (برگهٔ لبه‌تا با درخشش نئونی ملایم)

private struct PdfPageShape: Shape {
    func path(in r: CGRect) -> Path {
        let cut = r.width * 0.3
        let rad = r.width * 0.14
        var p = Path()
        p.move(to: CGPoint(x: r.minX + rad, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - cut, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY + cut))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - rad))
        p.addQuadCurve(to: CGPoint(x: r.maxX - rad, y: r.maxY), control: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + rad, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.minX, y: r.maxY - rad), control: CGPoint(x: r.minX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + rad))
        p.addQuadCurve(to: CGPoint(x: r.minX + rad, y: r.minY), control: CGPoint(x: r.minX, y: r.minY))
        p.closeSubpath()
        return p
    }
}

private struct PdfFoldShape: Shape {
    func path(in r: CGRect) -> Path {
        let cut = r.width * 0.3
        var p = Path()
        p.move(to: CGPoint(x: r.maxX - cut, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - cut, y: r.minY + cut))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY + cut))
        p.closeSubpath()
        return p
    }
}

struct PdfGlyph: View {
    let size: CGFloat

    var body: some View {
        ZStack {
            PdfPageShape().fill(pdfGradient)
            PdfFoldShape().fill(Color.white.opacity(0.35))
            Text("PDF")
                .font(.system(size: size * 0.24, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
                .offset(y: size * 0.12)
        }
        .frame(width: size * 0.8, height: size)
        .shadow(color: Color.pdfViolet.opacity(0.55), radius: size * 0.2)
        .accessibilityHidden(true)
    }
}

// MARK: - گزینهٔ PDF داخل کادر ویرایش (Overlay؛ اندازه و چیدمان صفحه را تغییر نمی‌دهد)

/// آیکون برگهٔ PDF؛ بازسازی دقیق ic_pdf.xml نسخهٔ اندروید (viewport ‏۶۴×۶۴)
private struct PdfAndroidIcon: View {
    /// ضلع آیکون به نقطه (در اندروید ۲۶dp؛ در iOS با مقیاس صفحه بزرگ می‌شود)
    let size: CGFloat

    private enum Part { case page, fold, lines, letters }

    private struct PartShape: Shape {
        let part: Part

        func path(in rect: CGRect) -> Path {
            let s = rect.width / 64
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * s, y: rect.minY + y * s) }
            var path = Path()
            switch part {
            case .page:
                path.move(to: p(18, 6))
                path.addLine(to: p(38, 6))
                path.addLine(to: p(50, 18))
                path.addLine(to: p(50, 54))
                path.addArc(tangent1End: p(50, 58), tangent2End: p(46, 58), radius: 4 * s)
                path.addLine(to: p(18, 58))
                path.addArc(tangent1End: p(14, 58), tangent2End: p(14, 54), radius: 4 * s)
                path.addLine(to: p(14, 10))
                path.addArc(tangent1End: p(14, 6), tangent2End: p(18, 6), radius: 4 * s)
                path.closeSubpath()
            case .fold:
                path.move(to: p(38, 6))
                path.addLine(to: p(38, 14))
                path.addArc(tangent1End: p(38, 18), tangent2End: p(42, 18), radius: 4 * s)
                path.addLine(to: p(50, 18))
                path.closeSubpath()
            case .lines:
                path.move(to: p(22, 26)); path.addLine(to: p(42, 26))
                path.move(to: p(22, 32)); path.addLine(to: p(34, 32))
            case .letters:
                // P
                path.move(to: p(21, 50)); path.addLine(to: p(21, 40)); path.addLine(to: p(25, 40))
                path.addCurve(to: p(25, 46), control1: p(29, 40), control2: p(29, 46))
                path.addLine(to: p(21, 46))
                // D
                path.move(to: p(31, 40)); path.addLine(to: p(33, 40))
                path.addCurve(to: p(33, 50), control1: p(39.67, 40), control2: p(39.67, 50))
                path.addLine(to: p(31, 50)); path.closeSubpath()
                // F
                path.move(to: p(40, 50)); path.addLine(to: p(40, 40)); path.addLine(to: p(46, 40))
                path.move(to: p(40, 45)); path.addLine(to: p(45, 45))
            }
            return path
        }
    }

    var body: some View {
        let s: CGFloat = size / 64
        ZStack {
            PartShape(part: .page).stroke(Color(fixedHex: 0x7C3AED).opacity(0.33), lineWidth: 5 * s)
            PartShape(part: .page).fill(LinearGradient(
                colors: [Color(fixedHex: 0x6366F1), Color(fixedHex: 0x7C3AED)],
                startPoint: UnitPoint(x: 14 / 64, y: 6 / 64), endPoint: UnitPoint(x: 50 / 64, y: 58 / 64)))
            PartShape(part: .page).stroke(Color(fixedHex: 0xC4B5FD).opacity(0.85), lineWidth: 1.2 * s)
            PartShape(part: .fold).fill(Color(fixedHex: 0xE0E7FF))
            PartShape(part: .lines).stroke(Color.white.opacity(0.8), style: StrokeStyle(lineWidth: 2.5 * s, lineCap: .round))
            PartShape(part: .letters).stroke(Color.white, style: StrokeStyle(lineWidth: 1.8 * s, lineCap: .round, lineJoin: .round))
        }
        .frame(width: size, height: size)
    }
}

/// لمس: کمی تیره و کوچک می‌شود؛ ناحیهٔ لمس کمی از ظاهر بزرگ‌تر است (ظاهر ۳۸، لمس ۴۴)
private struct PdfChipPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .brightness(configuration.isPressed ? -0.12 : 0)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .padding(3)
            .contentShape(Capsule())
            .padding(-3)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

/// دکمهٔ PDF داخل کادر ویرایش؛ ابعاد و رنگ‌ها عیناً از نسخهٔ اندروید (bg_pdf_chip / bg_pdf_glow / fragment_studio):
/// ارتفاع ۳۸ (آیکون ۲۶ + ۶ بالا و پایین)، فاصلهٔ کناری ۱۴ و ۱۰، متن ۱۳ بولد، فاصلهٔ متن و آیکون ۶،
/// گرادیان افقی indigo600←violet600، حاشیهٔ ۱ با indigo300، هالهٔ بیضی ۹۶×۶۴ با گرادیان شعاعی ۵۲
struct PdfEditorBadge: View {
    let visible: Bool
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let indigo600 = Color(fixedHex: 0x4F46E5)
    private static let violet600 = Color(fixedHex: 0x7C3AED)
    private static let indigo300 = Color(fixedHex: 0xA5B4FC)

    /// اندروید با dp و عرض مرجع ۳۶۰ طراحی شده؛ برای اینکه نسبت دکمه به صفحه و کادر ویرایش در آیفون همان بماند،
    /// همهٔ اندازه‌ها با عرض صفحه مقیاس می‌گیرند (۳۶۰ ← ۱٫۰، ۳۹۳ ← ۱٫۰۹، ۴۳۰ ← ۱٫۱۹) و از ۱٫۲۵ بزرگ‌تر نمی‌شوند.
    static let scale: CGFloat = min(1.25, max(1.0, UIScreen.main.bounds.width / 360))
    /// روی گوشی اندرویدی که اسکرین‌شات از آن گرفته شده، نوشتهٔ ۱۳sp با اندازهٔ فونت سیستم حدود ۱۲۵٪ نمایش داده می‌شود
    /// (ارتفاع حروف «PDF» ≈ ۳۱٪ ارتفاع دکمه). برای شبیه‌شدن به همان ظاهر، نوشته در iOS هم به همین نسبت بزرگ‌تر است.
    static let textBoost: CGFloat = 1.25
    /// برگهٔ PDF در همان اسکرین‌شات حدود ۹۰٪ اندازهٔ تئوری دیده می‌شود؛ ارتفاع کپسول (۳۸) ثابت می‌ماند
    static let iconSide: CGFloat = 24
    /// فاصلهٔ دکمه از لبهٔ چپ و پایین کادر ویرایش، مطابق اندازه‌گیری روی اندروید (۵ و ۱۲ dp)
    static var edgeLeading: CGFloat { 5 * scale }
    static var edgeBottom: CGFloat { 12 * scale }

    var body: some View {
        let k = Self.scale
        Button(action: action) {
            HStack(spacing: 6 * k) {
                Text("PDF")
                    .font(.vazir(13 * k * Self.textBoost, bold: true))
                    .foregroundColor(.white)
                PdfAndroidIcon(size: Self.iconSide * k)
            }
            .padding(.leading, 14 * k)
            .padding(.trailing, 10 * k)
            .padding(.vertical, ((38 - Self.iconSide) / 2) * k)   // ارتفاع کپسول همان ۳۸ می‌ماند
            .background(Capsule().fill(LinearGradient(colors: [Self.indigo600, Self.violet600],
                                                      startPoint: .leading, endPoint: .trailing)))
            .overlay(Capsule().stroke(Self.indigo300, lineWidth: 1))
        }
        .buttonStyle(PdfChipPressStyle())
        // هالهٔ نرم پشت دکمه؛ فقط پس‌زمینه است و اندازهٔ دکمه و چیدمان را تغییر نمی‌دهد
        .background(
            Ellipse()
                .fill(RadialGradient(colors: [Self.violet600.opacity(0.4), Self.violet600.opacity(0)],
                                     center: .center, startRadius: 0, endRadius: 52 * k))
                .frame(width: 96 * k, height: 64 * k)
                .allowsHitTesting(false)
        )
        .opacity(visible ? 1 : 0)
        .scaleEffect(reduceMotion ? 1 : (visible ? 1 : 0.85))
        .allowsHitTesting(visible)
        .animation(.easeOut(duration: reduceMotion ? 0.12 : 0.22), value: visible)
        .accessibilityHidden(!visible)
        .accessibilityLabel("انتخاب فایل PDF")
    }
}

// MARK: - انتخاب‌گر فایل استاندارد iOS (مستقیم با UIKit؛ فقط PDF؛ بدون مجوز اضافه)

/// انتخاب‌گر را مستقیماً روی بالاترین ViewController نشان می‌دهد (نه با .sheet در SwiftUI) تا بین بسته‌شدن
/// خودکار انتخاب‌گر و حالت Binding سیستم تداخلی پیش نیاید. فایل انتخاب‌شده به‌صورت «کپی موقت» تحویل
/// می‌شود (asCopy) که بدون دسترسی Security-Scoped و در هر نوع نصب کار می‌کند؛ کپی پس از پایان پاک می‌شود.
final class PdfPickerPresenter: NSObject, UIDocumentPickerDelegate, UIAdaptivePresentationControllerDelegate {
    private var onPick: ((URL) -> Void)?
    private var onCancel: (() -> Void)?

    /// false یعنی ViewController مناسب برای نمایش پیدا نشد
    func present(onPick: @escaping (URL) -> Void, onCancel: @escaping () -> Void) -> Bool {
        guard let top = Self.topViewController() else { return false }
        if top is UIDocumentPickerViewController { return true }   // انتخاب‌گر هم‌اکنون باز است
        self.onPick = onPick
        self.onCancel = onCancel
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.pdf], asCopy: true)
        picker.allowsMultipleSelection = false
        picker.delegate = self
        picker.presentationController?.delegate = self   // بستن با کشیدن به پایین هم گزارش شود
        top.present(picker, animated: true)
        return true
    }

    /// کاربر انتخاب‌گر را با کشیدن به پایین بست (در این حالت delegate اصلی صدا زده نمی‌شود)
    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        DebugLog.write("pdf: picker dismissed by swipe")
        let cancel = onCancel
        onPick = nil
        onCancel = nil
        DispatchQueue.main.async { cancel?() }
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        DebugLog.write("pdf: delegate didPick count=\(urls.count)")
        let handler = onPick
        let cancel = onCancel
        onPick = nil
        onCancel = nil
        DispatchQueue.main.async {
            if let url = urls.first { handler?(url) } else { cancel?() }
        }
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        DebugLog.write("pdf: delegate cancelled")
        let cancel = onCancel
        onPick = nil
        onCancel = nil
        DispatchQueue.main.async { cancel?() }
    }

    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let active = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        let window = active?.windows.first { $0.isKeyWindow } ?? active?.windows.first
        var top = window?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
}

// MARK: - اجزای مشترک پنجره‌ها

private struct PdfCloseButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(.onSurfaceVariant)
                .frame(width: 32, height: 32)
                .background(Circle().fill(Color.slate200.opacity(0.6)))
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("بستن")
    }
}

// MARK: - مجموعهٔ همهٔ پنجره‌های جریان PDF (روی صفحهٔ استودیو)

struct PdfImportOverlay: View {
    @ObservedObject var controller: PdfImportController
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            switch controller.phase {
            case .idle:
                EmptyView()
            case .chooseType:
                PdfTypeDialog(onSimple: { controller.chooseSimple() },
                              onSoon: { controller.chooseComingSoon() },
                              onClose: { controller.closeTypeDialog() })
                    .onAppear { DebugLog.write("pdf: type dialog shown") }
            case .extracting:
                PdfProgressDialog(controller: controller)
            case .confirmLarge:
                PdfChoiceDialog(title: nil, message: PdfStrings.largeMessage,
                                yesTitle: PdfStrings.largeYes, noTitle: PdfStrings.largeNo,
                                onAnswer: { controller.answerLarge(accept: $0) })
            case .confirmReplace:
                PdfChoiceDialog(title: PdfStrings.replaceTitle, message: PdfStrings.replaceMessage,
                                yesTitle: PdfStrings.replaceYes, noTitle: PdfStrings.replaceNo,
                                onAnswer: { controller.answerReplace(accept: $0) })
            case .success:
                PdfSuccessDialog(onClose: { controller.dismissSuccess() })
            case .failure(let error):
                PdfErrorDialog(error: error, onClose: { controller.dismissFailure() })
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: controller.phase)
    }
}

// MARK: - پنجرهٔ انتخاب نوع PDF

private struct PdfTypeRow: View {
    let title: String
    var subtitle: String? = nil
    let icon: String
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        Button(action: action) {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(enabled ? Color.tonalBg : Color.slate200.opacity(0.5))
                    Image(systemName: icon)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(enabled ? .tonalFg : .slate500)
                }
                .frame(width: 40, height: 40)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.vazir(16, bold: true)).foregroundColor(.slate900)
                    if let subtitle = subtitle {
                        Text(subtitle).font(.vazir(12)).foregroundColor(.slate500)
                    }
                }
                Spacer(minLength: 8)

                if enabled {
                    Image(systemName: "chevron.backward")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.indigo600)
                } else {
                    Text("به‌زودی")
                        .font(.vazir(11, bold: true))
                        .foregroundColor(.slate500)
                        .padding(.horizontal, 10)
                        .frame(height: 24)
                        .background(Capsule().fill(Color.slate200.opacity(0.7)))
                }
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 64)
            .background(shape.fill(Color.surface.opacity(enabled ? 1 : 0.5)))
            .overlay(shape.stroke(enabled ? Color.indigo600.opacity(0.55) : Color.outline.opacity(0.3), lineWidth: 1))
            .opacity(enabled ? 1 : 0.6)
        }
        .buttonStyle(PressStateStyle(shape: shape, layer: enabled ? .indigo600 : .clear,
                                     pressedOpacity: enabled ? 0.12 : 0))
        .accessibilityHint(enabled ? "" : "به‌زودی")
    }
}

private struct PdfTypeDialog: View {
    let onSimple: () -> Void
    let onSoon: () -> Void
    let onClose: () -> Void

    var body: some View {
        MaterialDialogHost(onDismiss: onClose) {
            DialogScroll {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        PdfGlyph(size: 34)
                        Text("نوع PDF را انتخاب کنید")
                            .font(.vazir(19, bold: true))
                            .foregroundColor(.slate900)
                        Spacer(minLength: 0)
                        PdfCloseButton(action: onClose)
                    }
                    PdfTypeRow(title: "ساده", subtitle: "استخراج تمام متن فایل، روی همین دستگاه",
                               icon: "text.alignright", enabled: true, action: onSimple)
                    PdfTypeRow(title: "پیشرفته", icon: "sparkles", enabled: false, action: onSoon)
                    PdfTypeRow(title: "تعاملی", icon: "bubble.left.and.bubble.right.fill", enabled: false, action: onSoon)
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 22)
            }
        }
    }
}

// MARK: - پنجرهٔ پیشرفت

private struct PdfProgressHero: View {
    let animated: Bool
    @State private var spin = false
    @State private var pulse = false

    var body: some View {
        ZStack {
            Circle().stroke(Color.pdfViolet.opacity(0.18), lineWidth: 4)
            Circle()
                .trim(from: 0, to: 0.28)
                .stroke(AngularGradient(gradient: Gradient(stops: [
                    .init(color: Color.pdfViolet.opacity(0), location: 0),
                    .init(color: Color.pdfViolet, location: 0.28)
                ]), center: .center), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(spin ? 360 : 0))
            ForEach(0..<3, id: \.self) { i in
                ZStack {
                    Circle().fill(Color.pdfIndigo).frame(width: 5, height: 5).offset(y: -50)
                }
                .frame(width: 104, height: 104)
                .rotationEffect(.degrees(Double(i) * 120 + (spin ? 360 : 0)))
                .opacity(0.75)
            }
            PdfGlyph(size: 46)
                .scaleEffect(pulse ? 1.05 : 0.97)
        }
        .frame(width: 104, height: 104)
        .onAppear {
            guard animated else { return }
            withAnimation(.linear(duration: 3).repeatForever(autoreverses: false)) { spin = true }
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) { pulse = true }
        }
    }
}

private struct PdfProgressBar: View {
    let fraction: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.surfaceHighest)
                Capsule()
                    .fill(pdfGradient)
                    .frame(width: geo.size.width * CGFloat(min(1, max(0, fraction))))
                    .opacity(fraction > 0 ? 1 : 0)
                    .shadow(color: Color.pdfViolet.opacity(0.5), radius: 4)
            }
        }
        .frame(height: 8)
        .animation(.easeOut(duration: 0.25), value: fraction)
    }
}

private struct PdfProgressDialog: View {
    @ObservedObject var controller: PdfImportController
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var percent: Int {
        if controller.extractionComplete { return 100 }
        return min(99, Int(controller.progress.fraction * 100))   // ۱۰۰٪ فقط پس از پایان واقعی
    }

    var body: some View {
        // لمس بیرون پنجره عملیات را لغو نمی‌کند (جلوگیری از لغو اتفاقی)
        MaterialDialogHost(onDismiss: {}) {
            DialogScroll {
                VStack(spacing: 14) {
                    HStack {
                        Spacer()
                        PdfCloseButton { controller.cancel() }
                    }
                    .padding(.bottom, -14)
                    PdfProgressHero(animated: !reduceMotion)
                    Text(PdfStrings.progressTitle)
                        .font(.vazir(18, bold: true))
                        .foregroundColor(.slate900)
                        .multilineTextAlignment(.center)
                    Text(Segmenter.faNum(percent) + "٪")
                        .font(.vazir(28, bold: true))
                        .foregroundColor(.indigo600)
                    PdfProgressBar(fraction: controller.extractionComplete ? 1 : Double(percent) / 100)
                    Text(controller.progress.total > 0
                         ? "\(Segmenter.faNum(controller.progress.done)) از \(Segmenter.faNum(controller.progress.total)) صفحه"
                         : "در حال باز کردن فایل…")
                        .font(.vazir(13))
                        .foregroundColor(.slate500)
                    GButton(title: "انصراف",
                            kind: .outlined(foreground: .rose600, border: Color.rose600.opacity(0.5)),
                            fullWidth: true) { controller.cancel() }
                        .padding(.top, 4)
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, 22)
            }
        }
    }
}

// MARK: - پنجره‌های تأیید (بیش از ۱۰۰ هزار واژه / جایگزینی متن فعلی)

private struct PdfChoiceDialog: View {
    let title: String?
    let message: String
    let yesTitle: String
    let noTitle: String
    let onAnswer: (Bool) -> Void

    var body: some View {
        MaterialDialogHost(onDismiss: { onAnswer(false) }) {   // لمس بیرون = «نه»؛ امن‌ترین گزینه
            DialogScroll {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 10) {
                        PdfGlyph(size: 34)
                        if let title = title {
                            Text(title).font(.vazir(20, bold: true)).foregroundColor(.slate900)
                        }
                        Spacer(minLength: 0)
                    }
                    Text(message)
                        .font(.vazir(15))
                        .foregroundColor(.onSurfaceVariant)
                        .lineSpacing(5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    VStack(spacing: 10) {
                        GButton(title: yesTitle, kind: .filled(.emerald600), fullWidth: true) { onAnswer(true) }
                        GButton(title: noTitle, kind: .filled(.rose600), fullWidth: true) { onAnswer(false) }
                    }
                    .padding(.top, 4)
                }
                .padding(24)
            }
        }
    }
}

// MARK: - پنجرهٔ موفقیت

private struct PdfCheckShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX + r.width * 0.22, y: r.minY + r.height * 0.54))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.43, y: r.minY + r.height * 0.74))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.80, y: r.minY + r.height * 0.30))
        return p
    }
}

private struct PdfSuccessDialog: View {
    let onClose: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    var body: some View {
        MaterialDialogHost(onDismiss: onClose) {
            DialogScroll {
                VStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(Color.emerald600)
                            .shadow(color: Color.emerald600.opacity(0.35), radius: 16)
                            .scaleEffect(appeared ? 1 : 0.6)
                        PdfCheckShape()
                            .trim(from: 0, to: appeared ? 1 : 0)
                            .stroke(Color.white, style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))
                            .frame(width: 44, height: 44)
                    }
                    .frame(width: 76, height: 76)
                    .padding(.top, 4)

                    Text(PdfStrings.successTitle)
                        .font(.vazir(20, bold: true))
                        .foregroundColor(.slate900)
                        .multilineTextAlignment(.center)
                    Text(PdfStrings.successBody)
                        .font(.vazir(15))
                        .foregroundColor(.onSurfaceVariant)
                        .lineSpacing(5)
                        .multilineTextAlignment(.center)
                }
                .padding(24)
            }
        }
        .onAppear {
            if reduceMotion {
                appeared = true
            } else {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) { appeared = true }
            }
        }
    }
}

// MARK: - پنجرهٔ خطا

private struct PdfErrorDialog: View {
    let error: PdfImportError
    let onClose: () -> Void

    var body: some View {
        MaterialDialogHost(onDismiss: onClose) {
            DialogScroll {
                VStack(spacing: 12) {
                    HStack {
                        Spacer()
                        PdfCloseButton(action: onClose)
                    }
                    .padding(.bottom, -14)
                    ZStack {
                        Circle().fill(Color.rose600)
                        Image(systemName: "exclamationmark")
                            .font(.system(size: 30, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .frame(width: 64, height: 64)

                    Text(PdfStrings.errorTitle)
                        .font(.vazir(20, bold: true))
                        .foregroundColor(.slate900)
                        .multilineTextAlignment(.center)
                    Text(PdfStrings.errorBody)
                        .font(.vazir(15))
                        .foregroundColor(.onSurfaceVariant)
                        .lineSpacing(5)
                        .multilineTextAlignment(.center)
                    if let reason = error.friendlyReason {
                        Text(reason)
                            .font(.vazir(13))
                            .foregroundColor(.slate500)
                            .lineSpacing(4)
                            .multilineTextAlignment(.center)
                    }
                    GButton(title: "باشه", kind: .filled(.indigo600), fullWidth: true, action: onClose)
                        .padding(.top, 6)
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, 22)
            }
        }
    }
}
