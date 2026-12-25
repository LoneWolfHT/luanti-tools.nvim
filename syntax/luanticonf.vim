if exists('b:current_syntax') | finish | endif
syntax match luantiConfComment /^\s*#.*$/ contains=@Spell
syntax match luantiConfKey /^\s*[^#=[:space:]][^=[:space:]]*\ze\s*=/ nextgroup=luantiConfEquals skipwhite
syntax match luantiConfEquals /=/ contained nextgroup=luantiConfBlock,luantiConfBool,luantiConfNumber,luantiConfValue skipwhite
syntax match luantiConfValue /\S.*$/ contained
syntax match luantiConfBool /\<\%(true\|false\)\>\s*$/ contained
syntax match luantiConfNumber /-\?\d\+\%(\.\d\+\)\?\s*$/ contained
syntax region luantiConfBlock start=/"""\s*$/ end=/^\s*"""\s*$/ contained
syntax match luantiConfGroup /^\s*\zs\%([^#=[:space:]]\+\s*=\s*{\|}\)\s*$/
highlight default link luantiConfComment Comment
highlight default link luantiConfKey Identifier
highlight default link luantiConfEquals Operator
highlight default link luantiConfValue String
highlight default link luantiConfBlock String
highlight default link luantiConfBool Boolean
highlight default link luantiConfNumber Number
highlight default link luantiConfGroup Structure
let b:current_syntax = 'luanticonf'
