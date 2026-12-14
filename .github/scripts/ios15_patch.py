"""Apply the iOS 15 support patch to the Gooya iOS sources.

Runs inside GitHub Actions. Fails loudly if an expected pattern is missing.
"""
from __future__ import annotations

import pathlib
import sys

ROOT = pathlib.Path(".").resolve()
FAILED = False


def fail(msg: str) -> None:
    global FAILED
    FAILED = True
    print(f"::error::{msg}")


def read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def write(rel: str, text: str) -> None:
    (ROOT / rel).write_text(text, encoding="utf-8")


def replace_once(rel: str, old: str, new: str) -> None:
    text = read(rel)
    if old not in text:
        fail(f"pattern not found in {rel}")
        return
    write(rel, text.replace(old, new, 1))
    print(f"patched {rel}")


OLD_DEPLOY = '''deploymentTarget:
    iOS: "16.0"'''

NEW_DEPLOY = '''deploymentTarget:
    iOS: "15.0"'''

OLD_KEYBOARD = ".scrollDismissesKeyboard(.interactively)"
NEW_KEYBOARD = ".gooyaDismissKeyboardOnScroll()"

OLD_LAYOUT_HEAD = """struct FlowLayout: Layout {
    var spacing: CGFloat = 6
    var lineSpacing: CGFloat = 4
    var rightToLeft: Bool = true
"""

NEW_LAYOUT_HEAD = """/// چینش ردیفی دکمهها.
/// روی iOS ۱۶ و بالاتر دقیقاً مثل قبل است؛ روی نسخههای قدیمیتر یک ردیف افقی قابل اسکرول.
struct FlowLayout<Content: View>: View {
    var spacing: CGFloat
    var lineSpacing: CGFloat
    var rightToLeft: Bool
    private let content: Content

    init(spacing: CGFloat = 6, lineSpacing: CGFloat = 4, rightToLeft: Bool = true,
         @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.lineSpacing = lineSpacing
        self.rightToLeft = rightToLeft
        self.content = content()
    }

    var body: some View {
        if #available(iOS 16.0, *) {
            FlowLayout16(spacing: spacing, lineSpacing: lineSpacing, rightToLeft: rightToLeft) {
                content
            }
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: spacing) { content }
            }
        }
    }
}

@available(iOS 16.0, *)
struct FlowLayout16: Layout {
    var spacing: CGFloat = 6
    var lineSpacing: CGFloat = 4
    var rightToLeft: Bool = true
"""

KEYBOARD_HELPER = """
// MARK: - بستن صفحهکلید با کشیدن صفحه (فقط iOS ۱۶ به بالا)

extension View {
    @ViewBuilder
    func gooyaDismissKeyboardOnScroll() -> some View {
        if #available(iOS 16.0, *) {
            self.scrollDismissesKeyboard(.interactively)
        } else {
            self
        }
    }
}
"""

SIZE_NEEDLE = "    func sizeThatFits(_ proposal: ProposedViewSize, uiView:"


def guard_size_that_fits(rel: str) -> None:
    text = read(rel)
    if SIZE_NEEDLE not in text:
        fail(f"sizeThatFits not found in {rel}")
        return
    count = text.count(SIZE_NEEDLE)
    write(rel, text.replace(SIZE_NEEDLE, "    @available(iOS 16.0, *)\n" + SIZE_NEEDLE))
    print(f"guarded {count} sizeThatFits in {rel}")


replace_once("ios/project.yml", OLD_DEPLOY, NEW_DEPLOY)
replace_once("ios/Gooya/UI/StudioView.swift", OLD_KEYBOARD, NEW_KEYBOARD)
replace_once("ios/Gooya/UI/Components.swift", OLD_LAYOUT_HEAD, NEW_LAYOUT_HEAD)

components = read("ios/Gooya/UI/Components.swift")
if "gooyaDismissKeyboardOnScroll" not in components:
    write("ios/Gooya/UI/Components.swift", components.rstrip("\n") + "\n" + KEYBOARD_HELPER)
    print("appended keyboard helper to ios/Gooya/UI/Components.swift")

guard_size_that_fits("ios/Gooya/UI/Components.swift")
guard_size_that_fits("ios/Gooya/UI/MaterialField.swift")

if FAILED:
    sys.exit(1)

print("patch applied")
