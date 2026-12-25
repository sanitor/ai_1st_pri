"""Synthetic prompts shared by all loopback providers."""


def format_question(localized=False):
    if localized:
        title = "新版封面要导出成哪种格式？"
        options = (("PNG", "保留透明背景和清晰的文字，适合后续排版，文件会大一些。"),
                   ("JPG", "使用白色背景，压缩图片体积，方便在手机上快速预览和分享。"))
        if localized == "wrapped":
            suffix = "如果后面还要继续调整配色，请把原始文件一起保留，交付时再根据实际显示效果选择最终版本。"
            options = tuple((label, detail + suffix) for label, detail in options)
    else:
        title = "Choose format"
        options = (("PNG", "PNG file"), ("JPG", "JPG file"))
    return dict(header="Format", question=title,
                options=[dict(label=label, description=detail) for label, detail in options])
