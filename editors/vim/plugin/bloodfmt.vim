" bloodfmt for Vim: formats .blood files when you save them.
" Copy this file to ~/.vim/plugin/bloodfmt.vim (install.sh does it).
"
"   :BloodFmt                      format the current buffer now
"   let g:bloodfmt_on_save = 0     turn off formatting on save

if exists('g:loaded_bloodfmt') || has('nvim')
  finish
endif
let g:loaded_bloodfmt = 1

function! s:Format() abort
  if !executable('bloodfmt')
    return
  endif
  let l:before = getline(1, '$')
  let l:out = systemlist('bloodfmt', l:before)
  " On failure, leave the buffer as it is.
  if v:shell_error != 0 || empty(l:out) || l:out ==# l:before
    return
  endif
  let l:view = winsaveview()
  call setline(1, l:out)
  if line('$') > len(l:out)
    silent execute (len(l:out) + 1) . ',$delete _'
  endif
  call winrestview(l:view)
endfunction

command! BloodFmt call s:Format()

augroup bloodfmt
  autocmd!
  autocmd BufWritePre *.blood if get(g:, 'bloodfmt_on_save', 1) | call s:Format() | endif
augroup END
