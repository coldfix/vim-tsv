if exists("b:tsv_loaded")
   finish
endif
let b:tsv_loaded = 1

setlocal nowrap
setlocal list
setlocal listchars=tab:·\ \|

augroup tsv
    autocmd! * <buffer>
    autocmd FileType tsv,csv call tsv#Refresh()
    autocmd BufEnter,BufRead,BufWinEnter,WinEnter <buffer> call tsv#Refresh()
    autocmd TextChanged,TextChangedI <buffer> call tsv#SetTabs()
    autocmd BufWinLeave <buffer> call tsv#CloseHeader()
augroup END

augroup tsv_global
    autocmd!
    autocmd WinScrolled,WinResized * if tsv#IsTsv() | call tsv#Refresh() | endif
    autocmd WinClosed * call tsv#OnWinClosed(str2nr(expand('<amatch>')))
    autocmd BufEnter * call tsv#CheckHeader()
    autocmd ColorScheme * call tsv#Highlight()
augroup END

setlocal noexpandtab
call tsv#Refresh()
