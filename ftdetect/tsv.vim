au BufRead,BufNewFile *.tsv setfiletype tsv

augroup tsv_csv
    autocmd!
    autocmd BufNewFile *.csv setfiletype csv
    autocmd BufReadCmd *.csv call tsv#CsvRead(expand('<amatch>'), 1)
    autocmd FileReadCmd *.csv call tsv#CsvRead(expand('<amatch>'), 0)
    autocmd BufWriteCmd *.csv call tsv#CsvWrite(expand('<amatch>'), 1)
    autocmd FileWriteCmd *.csv call tsv#CsvWrite(expand('<amatch>'), 0)
augroup END
