; 本文件覆盖 Neovim 自带 runtime 的 markdown_inline/highlights.scm（无 ; extends，故整体替换）。
; 三处改动：
;   1) 不再隐藏 [ ] —— 全引用链接 / 折叠引用链接 / 快捷链接的方括号保留显示。
;      原因：笔记里 "[桂林古本·太阳病篇6.24]" 这类出处标注会被解析成 shortcut_link，
;      原查询把 [ 和 ] conceal 成空，导致看不见。
;   2) 不再隐藏粗体/斜体星号定界符（emphasis_delimiter）—— 四个 * 外壳始终保留显示，
;      内部加粗/斜体由 @markup.strong / @markup.italic 负责。
;   3) 2027-01-01 清掉全部 #set! conceal 规则（含反引号、行内链接、图片、HTML 实体）：
;      当时为 render-markdown 仅表格预览时渲染态 conceallevel=3 不连带隐藏而行内内容；
;      同日稍后 render-markdown 已整体停用，此清理保留（全局 conceallevel=0 下无副作用，
;      且将来若恢复任何 conceal 渲染也不会隐藏这些原文）。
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

; 行内代码反引号定界符（code_span_delimiter）不单列规则：0.13 起 conceal 只认
; #set! conceal 元数据，@conceal 捕获名是空操作且名字与"保留显示"意图相反
;（2027-01-01 移除该规则，作者：WorkBuddy）；整段已由上方 (code_span) @markup.raw
; 覆盖，反引号自然保留显示（原为 conceal ""）。

; 行内链接：保留全部语法字符显示（原为 conceal ""）
(inline_link
  [
    "["
    "]"
    "("
    (link_destination)
    ")"
  ] @markup.link)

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

; 图片链接：保留全部语法字符显示（原为 conceal ""）
(image
  [
    "!"
    "["
    "]"
    "("
    (link_destination)
    ")"
  ] @markup.link)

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

; HTML 实体：保留原文显示（原为替换成对应字符的 conceal）
((entity_reference) @character.special
  (#eq? @character.special "&nbsp;"))

((entity_reference) @character.special
  (#eq? @character.special "&lt;"))

((entity_reference) @character.special
  (#eq? @character.special "&gt;"))

((entity_reference) @character.special
  (#eq? @character.special "&amp;"))

((entity_reference) @character.special
  (#eq? @character.special "&quot;"))

((entity_reference) @character.special
  (#any-of? @character.special "&ensp;" "&emsp;"))