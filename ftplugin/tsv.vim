if exists("b:tsv_loaded")
   finish
endif
let b:tsv_loaded = 1

setlocal nowrap
setlocal list
setlocal listchars=tab:·\ \|

augroup tsv
    autocmd! * <buffer>
    autocmd FileType tsv call tsv#Refresh()
    autocmd BufEnter <buffer> call tsv#Refresh()
    autocmd BufRead <buffer> call tsv#Refresh()
    autocmd TextChanged <buffer> call tsv#Refresh()
    autocmd TextChangedI <buffer> call tsv#Refresh()
    autocmd BufWinEnter <buffer> call tsv#Refresh()
    autocmd WinEnter <buffer> call tsv#Refresh()
    autocmd BufWinLeave <buffer> call tsv#CloseHeader()
    autocmd WinScrolled,WinResized * if &filetype ==# 'tsv' | call tsv#Refresh() | endif
    autocmd WinClosed * call tsv#CloseHeader(str2nr(expand('<amatch>')))
augroup END

setlocal noexpandtab
