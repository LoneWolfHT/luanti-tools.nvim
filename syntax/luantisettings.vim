if exists('b:current_syntax') | finish | endif
syntax match luantiSettingsComment /^#.*$/ contains=@Spell
syntax match luantiSettingsSection /^\[.*\]\%(\s*\[\w\+\]\)\?$/
syntax match luantiSettingsName /^[[:alnum:]_.-]\+\ze\s*(/ nextgroup=luantiSettingsTitle skipwhite
syntax region luantiSettingsTitle start=/(/ end=/)/ contained oneline contains=luantiSettingsNested,@Spell nextgroup=luantiSettingsContext,luantiSettingsType skipwhite
syntax region luantiSettingsNested start=/(/ end=/)/ contained oneline contains=luantiSettingsNested
syntax match luantiSettingsContext /\[\w\+\]/ contained nextgroup=luantiSettingsType skipwhite
syntax match luantiSettingsType /\<\%(int\|string\|bool\|float\|enum\|path\|filepath\|key\|flags\|noise_params_2d\|noise_params_3d\|v3f\)\>/ contained nextgroup=luantiSettingsBool,luantiSettingsNumber,luantiSettingsDefault skipwhite
syntax match luantiSettingsDefault /\S.*$/ contained
syntax match luantiSettingsNumber /-\?\d.*$/ contained
syntax keyword luantiSettingsBool true false contained
highlight default link luantiSettingsComment Comment
highlight default link luantiSettingsSection Title
highlight default link luantiSettingsName Identifier
highlight default link luantiSettingsTitle String
highlight default link luantiSettingsNested String
highlight default link luantiSettingsContext PreProc
highlight default link luantiSettingsType Type
highlight default link luantiSettingsDefault Constant
highlight default link luantiSettingsNumber Number
highlight default link luantiSettingsBool Boolean
let b:current_syntax = 'luantisettings'
