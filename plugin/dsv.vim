if exists("g:loaded_dsv")
    finish
endif
let g:loaded_dsv = 1

call dsv#header#DefineHighlight()

augroup dsv_global
    autocmd!
    autocmd ColorScheme * call dsv#header#DefineHighlight()
    " WinScrolled also fires for resizes and horizontal scrolling
    autocmd WinScrolled * if &filetype ==# 'csv' | call dsv#csv#PadRefresh() | endif
    autocmd WinScrolled * if &filetype ==# 'tsv' | call dsv#tsv#SetTabs() | endif
    autocmd WinScrolled * if &filetype ==# 'tsv' | call dsv#tsv#RefreshHeader() | endif
    autocmd WinScrolled * if &filetype ==# 'csv' | call dsv#csv#RefreshHeader() | endif
    autocmd WinClosed * call dsv#header#Close(str2nr(expand('<amatch>')))
augroup END
