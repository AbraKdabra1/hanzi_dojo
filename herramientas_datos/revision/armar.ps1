# Arma el .docx con las partes que deja documento.pl.
#   armar.ps1 CARPETA SALIDA.docx
param([Parameter(Mandatory)][string]$Carpeta, [Parameter(Mandatory)][string]$Salida)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
if (Test-Path -LiteralPath $Salida) { throw "Ya existe: $Salida" }
$zip = [System.IO.Compression.ZipFile]::Open($Salida, 'Create')
try {
    foreach ($parte in '[Content_Types].xml', '_rels/.rels', 'word/document.xml', 'word/_rels/document.xml.rels', 'word/styles.xml', 'word/footer1.xml') {
        [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, (Join-Path $Carpeta $parte), $parte, 'Optimal')
    }
} finally { $zip.Dispose() }
