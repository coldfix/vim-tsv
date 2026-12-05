if exists("g:loaded_tsv")
    finish
endif
let g:loaded_tsv = 1

call tsv#DefineHighlight()

augroup tsv_global
    autocmd!
    autocmd ColorScheme * call tsv#DefineHighlight()
    " WinScrolled also fires for resizes and horizontal scrolling
    autocmd WinScrolled * if &filetype ==# 'csv' | call tsv#PadRefresh() | endif
    autocmd WinScrolled * if &filetype ==# 'tsv' | call tsv#SetTabs() | endif
    autocmd WinScrolled * if index(['tsv', 'csv'], &filetype) >= 0 | call tsv#RefreshHeader() | endif
    autocmd WinClosed * call tsv#HeaderClose(str2nr(expand('<amatch>')))
augroup END
