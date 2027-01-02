" Vim syntax file for Xaero's Minimap / World Map waypoint files

if exists("b:current_syntax")
  finish
endif

" Comments & Section Headings
syn match xaeroDimHeader "^# \[[^]]\+\]$"
syn match xaeroSection "^# [a-z0-9_-]\+$"
syn match xaeroComment "^#.*$" contains=xaeroDimHeader,xaeroSection

" Header 'sets:' line
syn match xaeroSetsKw "^sets\ze:" nextgroup=xaeroSetColon
syn match xaeroSetColon ":" contained nextgroup=xaeroSetName
syn match xaeroSetName "[^:]\+" contained nextgroup=xaeroSetColon

" Slime chunk seed line
syn match xaeroSeedKw "^slime_chunk_seed\ze:" nextgroup=xaeroSeedSep
syn match xaeroSeedSep ":" contained nextgroup=xaeroSeedVal
syn match xaeroSeedVal "-\?\d\+" contained

" Waypoint record positional chain:
" waypoint:name:initials:x:y:z:color:disabled:type:set:rotate_on_tp:tp_yaw:visibility_type:destination
syn match xaeroWpKw "^waypoint\ze:" nextgroup=xaeroC1
syn match xaeroC1  ":" contained nextgroup=xaeroName
syn match xaeroName "[^:]\+" contained nextgroup=xaeroC2
syn match xaeroC2  ":" contained nextgroup=xaeroInit
syn match xaeroInit "[^:]*" contained nextgroup=xaeroC3
syn match xaeroC3  ":" contained nextgroup=xaeroX
syn match xaeroX   "-\?\d\+" contained nextgroup=xaeroC4
syn match xaeroC4  ":" contained nextgroup=xaeroY
syn match xaeroY   "\(-\?\d\+\|\~\)" contained nextgroup=xaeroC5
syn match xaeroC5  ":" contained nextgroup=xaeroZ
syn match xaeroZ   "-\?\d\+" contained nextgroup=xaeroC6
syn match xaeroC6  ":" contained nextgroup=xaeroColor
syn match xaeroColor "\d\+" contained nextgroup=xaeroC7
syn match xaeroC7  ":" contained nextgroup=xaeroDisTrue,xaeroDisFalse
syn match xaeroDisTrue "true" contained nextgroup=xaeroC8
syn match xaeroDisFalse "false" contained nextgroup=xaeroC8
syn match xaeroC8  ":" contained nextgroup=xaeroType
syn match xaeroType "\d\+" contained nextgroup=xaeroC9
syn match xaeroC9  ":" contained nextgroup=xaeroSet
syn match xaeroSet "[^:]\+" contained nextgroup=xaeroC10
syn match xaeroC10 ":" contained nextgroup=xaeroFlagTrue,xaeroFlagFalse
syn match xaeroFlagTrue "true" contained nextgroup=xaeroC11
syn match xaeroFlagFalse "false" contained nextgroup=xaeroC11
syn match xaeroC11 ":" contained nextgroup=xaeroYaw
syn match xaeroYaw "-\?\d\+" contained nextgroup=xaeroC12
syn match xaeroC12 ":" contained nextgroup=xaeroVis
syn match xaeroVis "\d\+" contained nextgroup=xaeroC13
syn match xaeroC13 ":" contained nextgroup=xaeroDestTrue,xaeroDestFalse
syn match xaeroDestTrue "true" contained
syn match xaeroDestFalse "false" contained

hi def link xaeroDimHeader Title
hi def link xaeroSection   PreProc
hi def link xaeroComment   Comment
hi def link xaeroSetsKw    Keyword
hi def link xaeroSetColon  Delimiter
hi def link xaeroSetName   Type
hi def link xaeroSeedKw    Keyword
hi def link xaeroSeedSep   Delimiter
hi def link xaeroSeedVal   Number
hi def link xaeroWpKw      Keyword
hi def link xaeroName      Function
hi def link xaeroInit      Special
hi def link xaeroX         Number
hi def link xaeroY         Number
hi def link xaeroZ         Number
hi def link xaeroColor     Constant
hi def link xaeroDisTrue   Identifier
hi def link xaeroDisFalse  Comment
hi def link xaeroType      Comment
hi def link xaeroSet       Type
hi def link xaeroFlagTrue  Constant
hi def link xaeroFlagFalse Comment
hi def link xaeroYaw       Comment
hi def link xaeroVis       Comment
hi def link xaeroDestTrue  Constant
hi def link xaeroDestFalse Comment
hi def link xaeroC1        Delimiter
hi def link xaeroC2        Delimiter
hi def link xaeroC3        Delimiter
hi def link xaeroC4        Delimiter
hi def link xaeroC5        Delimiter
hi def link xaeroC6        Delimiter
hi def link xaeroC7        Delimiter
hi def link xaeroC8        Delimiter
hi def link xaeroC9        Delimiter
hi def link xaeroC10       Delimiter
hi def link xaeroC11       Delimiter
hi def link xaeroC12       Delimiter
hi def link xaeroC13       Delimiter

let b:current_syntax = "xaerowaypoints"
