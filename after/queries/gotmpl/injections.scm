; extends

; Highlight the literal text between template actions as the host language,
; picked from the file name (foo.yaml.tmpl -> yaml, foo.conf.tmpl -> nginx).
; See the `inject-tmpl-host!` directive in lua/plugins/treesitter.lua.
((text) @injection.content
  (#inject-tmpl-host!)
  (#set! injection.combined))
