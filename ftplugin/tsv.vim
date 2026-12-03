if exists("b:tsv_loaded")
   finish
endif
let b:tsv_loaded = 1

setlocal nowrap
setlocal list
setlocal listchars=tab:·\ \|

augroup tsv
    autocmd! * <buffer>
    autocmd FileType tsv call tsv#SetTabs()
    autocmd BufEnter <buffer> call tsv#SetTabs()
    autocmd BufRead <buffer> call tsv#SetTabs()
    autocmd TextChanged <buffer> call tsv#SetTabs()
    autocmd TextChangedI <buffer> call tsv#SetTabs()
    autocmd BufWinEnter <buffer> call tsv#SetTabs()
    autocmd WinEnter <buffer> call tsv#SetTabs()
    autocmd WinScrolled,WinResized * if &filetype ==# 'tsv' | call tsv#SetTabs() | endif
augroup END

setlocal noexpandtab
if exists("b:tsv_header_lines")
    call tsv#Header(b:tsv_header_lines)
else
    call tsv#Header(1)
endif
