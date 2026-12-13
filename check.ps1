# Verificare rapida: sourcemap + type-check strict + lint
$env:PATH = "$env:USERPROFILE\.rokit\bin;$env:PATH"
rojo sourcemap default.project.json -o sourcemap.json | Out-Null
if (-not (Test-Path globalTypes.d.luau)) { Invoke-WebRequest https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau -OutFile globalTypes.d.luau }
$out = & luau-lsp analyze --definitions=globalTypes.d.luau --sourcemap=sourcemap.json --no-strict-dm-types src 2>&1 | Where-Object { "$_" -notmatch '\[INFO\]|\[WARN\] client does not' }
$out | ForEach-Object { "$_" }
selene src
