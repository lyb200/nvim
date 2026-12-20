" 覆盖 vim-translator 自带的 autoload/health/translator.vim。
"
" 插件那个脚本是 2019 年写的，用的是 health#report_ok / health#report_error
" 这一组老 API。Neovim 0.12 已经把它们整组删掉（改成 vim.health.*），
" 所以 :checkhealth 一跑到 translator 就抛 E117/E5009，并把后面所有插件的
" 检查一起中断 —— 这才是「checkhealth 只跑一半」的真正原因。
"
" 注意：Neovim 查找 health 的规则是「先找 autoload/health/<名字>.vim 里的
" health#<名字>#check()，找不到才去 require lua 模块」，所以覆盖必须也用
" 同名的 autoload 脚本，放在用户配置目录里靠前的位置，才能盖住插件的版本。
"
" 检查项保持插件原本的意图：有没有异步 job 支持、有没有浮动窗口。
function! health#translator#check() abort
  call v:lua.vim.health.start('translator')

  if exists('*jobstart')
    call v:lua.vim.health.ok('Async job support available (jobstart)')
  else
    call v:lua.vim.health.error('jobstart() not found; vim-translator needs async job support')
  endif

  if exists('*nvim_open_win')
    call v:lua.vim.health.ok('Floating window support available (nvim_open_win)')
  else
    call v:lua.vim.health.error('Floating window is missing on this Neovim build')
  endif

  let l:py = empty($PYTHON3_HOST_PROG) ? (executable('python3') ? 'python3' : (executable('python') ? 'python' : '')) : $PYTHON3_HOST_PROG
  if !empty(l:py)
    call v:lua.vim.health.ok('Python found: ' . l:py)
  else
    call v:lua.vim.health.warn('Python not found; the Google/Bing translator needs it')
  endif

  call v:lua.vim.health.ok('用本地覆盖版，插件自带的 health 脚本是 0.12 已不支持的旧 API')
endfunction