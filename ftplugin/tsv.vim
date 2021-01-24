if exists("b:loaded_tsv")
   finish
endif
let b:loaded_tsv = 1

setlocal nowrap
setlocal list
setlocal listchars=tab:·\ \|

if !exists('b:Delim')
    let b:Delim = "\t"
endif
if !exists('b:HeaderLines')
    let b:HeaderLines = 1
endif

augroup tsv
    autocmd! * <buffer>
    autocmd FileType tsv call tsv#SetTabs()
    autocmd BufEnter <buffer> call tsv#SetTabs()
    autocmd BufRead <buffer> call tsv#SetTabs()
    autocmd TextChanged <buffer> call tsv#SetTabs()
    autocmd TextChangedI <buffer> call tsv#SetTabs()
augroup END

call tsv#Header(b:HeaderLines)
