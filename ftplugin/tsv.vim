if exists("b:tsv_loaded")
   finish
endif
let b:tsv_loaded = 1

setlocal nowrap
setlocal list
setlocal listchars=tab:·\ \|

if !exists('b:tsv_delim')
    let b:tsv_delim = "\t"
endif
if !exists('b:tsv_header_lines')
    let b:tsv_header_lines = 1
endif

augroup tsv
    autocmd! * <buffer>
    autocmd FileType tsv call tsv#SetTabs()
    autocmd BufEnter <buffer> call tsv#SetTabs()
    autocmd BufRead <buffer> call tsv#SetTabs()
    autocmd TextChanged <buffer> call tsv#SetTabs()
    autocmd TextChangedI <buffer> call tsv#SetTabs()
augroup END

noautocmd call tsv#Header(b:tsv_header_lines)
