setlocal nowrap
setlocal list
setlocal listchars=tab:·\ \|

let g:tabMin   = 4
let g:tabPad   = 3
let g:tabAlign = 2
let b:Delim    = "\t"

augroup tsv
    autocmd! * <buffer>
    autocmd FileType tsv call tsv#SetTabs()
    autocmd BufEnter <buffer> call tsv#SetTabs()
    autocmd BufRead <buffer> call tsv#SetTabs()
    autocmd TextChanged <buffer> call tsv#SetTabs()
    autocmd TextChangedI <buffer> call tsv#SetTabs()
augroup END

call tsv#Header(1)
