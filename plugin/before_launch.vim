" before_launch.vim: what visitors would trip over in your pages, in the quickfix list
" Maintainer: LaunchYay <https://launchyay.com>
" License:    MIT

if exists('g:loaded_before_launch')
  finish
endif
let g:loaded_before_launch = 1

command! -nargs=? -complete=dir BeforeLaunch call before_launch#Run(<q-args>)
