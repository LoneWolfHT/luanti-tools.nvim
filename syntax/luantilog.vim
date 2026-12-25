if exists('b:current_syntax') | finish | endif
syntax match luantiLogTime /^\d\{4}-\d\d-\d\d \d\d:\d\d:\d\d:/ nextgroup=luantiLogError,luantiLogWarning,luantiLogAction,luantiLogInfo,luantiLogVerbose skipwhite
syntax match luantiLogError /\<ERROR\[[^]]*\]:.*$/ contains=luantiLogPath
syntax match luantiLogWarning /\<WARNING\[[^]]*\]:.*$/ contains=luantiLogPath
syntax match luantiLogAction /\<ACTION\[[^]]*\]:/
syntax match luantiLogInfo /\<INFO\[[^]]*\]:/
syntax match luantiLogVerbose /\<\%(VERBOSE\|TRACE\)\[[^]]*\]:.*$/
syntax match luantiLogPath /[[:alnum:]_.\/~+-]\+\.lua:\d\+/
highlight default link luantiLogTime Comment
highlight default link luantiLogError DiagnosticError
highlight default link luantiLogWarning DiagnosticWarn
highlight default link luantiLogAction Function
highlight default link luantiLogInfo Identifier
highlight default link luantiLogVerbose Comment
highlight default link luantiLogPath Underlined
let b:current_syntax = 'luantilog'
