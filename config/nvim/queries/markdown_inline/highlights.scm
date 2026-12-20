; 本文件覆盖 Neovim 自带 runtime 的 markdown_inline/highlights.scm（无 ; extends，故整体替换）。
; 唯一改动：不再隐藏 [ ] —— 全引用链接 / 折叠引用链接 / 快捷链接的方括号保留显示。
; 原因：笔记里 "[桂林古本·太阳病篇6.24]" 这类出处标注会被解析成 shortcut_link，
; 原查询把 [ 和 ] conceal 成空，导致看不见。真正的行内链接 [文本](url) 仍照旧隐藏。
; 文件来源：D:\neovim\share\nvim\runtime\queries\markdown_inline\highlights.scm

(code_span) @markup.raw @nospell

(emphasis) @markup.italic

(strong_emphasis) @markup.strong

(strikethrough) @markup.strikethrough

(shortcut_link
  (link_text) @nospell)

[
  (backslash_escape)
  (hard_line_break)
] @string.escape

; Conceal codeblock and text style markers
([
  (code_span_delimiter)
  (emphasis_delimiter)
] @conceal
  (#set! conceal ""))

; Conceal inline links
(inline_link
  [
    "["
    "]"
    "("
    (link_destination)
    ")"
  ] @markup.link
  (#set! conceal ""))

[
  (link_label)
  (link_text)
  (link_title)
  (image_description)
] @markup.link.label

((inline_link
  (link_destination) @_url) @_label
  (#set! @_label url @_url))

((image
  (link_destination) @_url) @_label
  (#set! @_label url @_url))

; Conceal image links
(image
  [
    "!"
    "["
    "]"
    "("
    (link_destination)
    ")"
  ] @markup.link
  (#set! conceal ""))

; 全引用链接：保留 [ ] 显示（原为 conceal ""）
(full_reference_link
  [
    "["
    "]"
    (link_label)
  ] @markup.link)

; 折叠引用链接：保留 [ ] 显示（原为 conceal ""）
(collapsed_reference_link
  [
    "["
    "]"
  ] @markup.link)

; 快捷链接：保留 [ ] 显示（原为 conceal ""）
(shortcut_link
  [
    "["
    "]"
  ] @markup.link)

[
  (link_destination)
  (uri_autolink)
  (email_autolink)
] @markup.link.url @nospell

((uri_autolink) @_url
  (#offset! @_url 0 1 0 -1)
  (#set! @_url url @_url))

(entity_reference) @nospell

; Replace common HTML entities.
((entity_reference) @character.special
  (#eq? @character.special "&nbsp;")
  (#set! conceal " "))

((entity_reference) @character.special
  (#eq? @character.special "&lt;")
  (#set! conceal "<"))

((entity_reference) @character.special
  (#eq? @character.special "&gt;")
  (#set! conceal ">"))

((entity_reference) @character.special
  (#eq? @character.special "&amp;")
  (#set! conceal "&"))

((entity_reference) @character.special
  (#eq? @character.special "&quot;")
  (#set! conceal "\""))

((entity_reference) @character.special
  (#any-of? @character.special "&ensp;" "&emsp;")
  (#set! conceal " "))