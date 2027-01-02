# stamp_pdf.py：为导出 PDF 盖印页眉（文件名）+ 页脚页码（2027-01-02，作者：WorkBuddy）
# 用法：python stamp_pdf.py <pdf路径> <页眉文字>
# 依赖：pymupdf（pip install pymupdf）
# 字体：嵌入系统宋体 simsun.ttc，保证各 PDF 阅读器显示一致。
#
# 2027-01-02 事故修复记录：
# 原实现用 reportlab 生成子集字体 + pypdf merge_page 合并，存在三重坑：
#   1) canvas.showPage() 重置当前字体，setFont 必须放在页循环内，否则第 2 页起
#      中文回退为 ZapfDingbats 实心方块，只剩 ASCII 数字（如文件名末尾的 "1"）；
#   2) reportlab 默认子集前缀 AAAAAA 常与浏览器打印正文自带的 SimSun 子集同名，
#      部分阅读器按 BaseFont 缓存字形导致串用；
#   3) 即使改前缀，多页 merge_page 资源重命名仍会使第 2 页起页眉显示方块。
# 改用 PyMuPDF 逐页嵌入宋体并直接绘制文本，绕开子集字体冲突，且速度与文件体积更优。
#
# 2027-01-02 豆包改动两处（均实测）：
#   a) 字形子集化：insert_font 嵌入的是整份宋体（18 MB，压缩后 9.3 MB），每份
#      导出 PDF 都白背这 9 MB。盖章后 subset_fonts() 只留实际用到的字，
#      1 页文档 9.53 MB → 0.23 MB，页眉页脚文字、字形渲染逐像素不变。
#   b) 一次写盘：原先"存盖章稿 → 重开 → 子集化 → 再存一份"，586 页文档实测
#      39.9 秒；改成内存里子集化后只写一次盘，同文档 22.2 秒，产物体积、
#      字体表、逐页像素与前者完全一致。子集化万一抛错，则丢弃整份、重开原文件
#      重盖一遍再写（慢一点但不会留下半改的文件）。
# 页眉页脚用纯黑（原为 0.45 灰，用户要求改深）。
import os
import sys
import tempfile

import fitz

FONT_SIZE = 9
MARGIN = 20
FONT_FILE = "C:/Windows/Fonts/simsun.ttc"
FONT_NAME = "WBSimSun"


def fit_text(face, text, max_width):
    """页眉按实际字宽截断，避免长文件名超出页宽；尾部加省略号。"""
    if face.text_length(text, fontsize=FONT_SIZE) <= max_width:
        return text
    ell = "…"
    lo, hi = 0, len(text)
    while lo < hi:
        mid = (lo + hi + 1) // 2
        if face.text_length(text[:mid] + ell, fontsize=FONT_SIZE) <= max_width:
            lo = mid
        else:
            hi = mid - 1
    return text[:lo] + ell


def stamp_pages(doc, face, use_embedded, header, color, w, h):
    """逐页盖页眉页脚。子集化失败要重盖时复用本函数。"""
    n = len(doc)
    for i, page in enumerate(doc):
        fontname = FONT_NAME if use_embedded else "china-s"
        if use_embedded:
            page.insert_font(fontname=FONT_NAME, fontfile=FONT_FILE)
        page.insert_text(
            ((w - face.text_length(header, fontsize=FONT_SIZE)) / 2, 30)
            if face else (w / 2 - len(header) * FONT_SIZE / 2, 30),
            header, fontname=fontname, fontsize=FONT_SIZE, color=color,
        )
        footer = f"第 {i + 1} 页 / 共 {n} 页"
        page.insert_text(
            ((w - face.text_length(footer, fontsize=FONT_SIZE)) / 2, h - 20)
            if face else (w / 2 - len(footer) * FONT_SIZE / 2, h - 20),
            footer, fontname=fontname, fontsize=FONT_SIZE, color=color,
        )


def main():
    src = sys.argv[1]
    title = sys.argv[2]
    doc = fitz.open(src)
    n = len(doc)
    rect = doc[0].rect
    w, h = rect.width, rect.height

    if os.path.exists(FONT_FILE):
        face = fitz.Font(fontfile=FONT_FILE)
        use_embedded = True
    else:
        face = None
        use_embedded = False

    header = fit_text(face, title, w - 2 * MARGIN) if face else title
    # 页眉页脚用纯黑（2027-01-02 豆包）：原先是 0.45 灰，打印和屏幕上都偏浅，
    # 用户要求改深。走黑色与正文同色，阅读器缩放后也清楚。
    color = (0, 0, 0)

    stamp_pages(doc, face, use_embedded, header, color, w, h)

    # 内存里做子集化；一旦抛错就丢弃这份、重开原文件重盖一遍（不带子集化）。
    # 这样最坏情况是"体积偏大但内容完整"，绝不会留下半改的成品。
    try:
        doc.subset_fonts()
    except Exception:
        doc.close()
        doc = fitz.open(src)
        stamp_pages(doc, face, use_embedded, header, color, w, h)

    # 同目录唯一临时文件（保证 os.replace 同卷原子替换）；失败时清理，不留残留
    fd, tmp = tempfile.mkstemp(
        prefix=".stamp-", suffix=".tmp.pdf", dir=os.path.dirname(os.path.abspath(src))
    )
    os.close(fd)
    try:
        doc.save(tmp, garbage=3, deflate=True)
        doc.close()
        try:
            os.replace(tmp, src)
        except PermissionError:
            # Windows 上 PDF 查看器打开原文件时 os.replace 会被拒（WinError 5），
            # 但以 r+b 原地截断重写通常仍可成功。
            import shutil
            with open(tmp, "rb") as s, open(src, "r+b") as d:
                d.seek(0)
                d.truncate()
                shutil.copyfileobj(s, d, 1024 * 1024)
                d.flush()
    finally:
        if os.path.exists(tmp):
            os.unlink(tmp)
    print("stamped", n, "pages")


if __name__ == "__main__":
    main()
