# Met a jour les assets d'icone de l'app YouggyDrome depuis les masters de design\.
# ASCII only (pas d'accent) : ce fichier a deja souffert d'un probleme d'encodage.
#
# SOURCE DE VERITE : design\youggydrome-logo.svg (vectoriel) et sa variante
# design\youggydrome-logo-foreground.svg (marque seule, fond transparent, pour le
# premier plan de l'icone adaptative Android).
#
# Historique : ce script agrandissait autrefois youggydrome-logo.webp (160x160) vers
# 1024 via WPF, ce qui donnait des icones molles. Cette version ne fait plus que
# recopier les rendus PNG des masters vectoriels, avec un controle de taille.
#
# Regenerer les masters PNG depuis le SVG (Python + cairosvg) :
#   python -c "import cairosvg; cairosvg.svg2png(url='design/youggydrome-logo.svg', write_to='design/youggydrome-logo-1024.png', output_width=1024, output_height=1024)"
#   python -c "import cairosvg; cairosvg.svg2png(url='design/youggydrome-logo-foreground.svg', write_to='design/youggydrome-icon-foreground-1024.png', output_width=1024, output_height=1024)"
# puis relancer ce script, puis :  dart run flutter_launcher_icons

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

$racine = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $PSScriptRoot))
$design = Join-Path $racine 'design'
$outDir = Join-Path $racine 'src\mobile\assets\images'
$MIN    = 1024

function Get-Dimensions([string]$Chemin) {
    $fs = [System.IO.File]::OpenRead($Chemin)
    try {
        $dec = [System.Windows.Media.Imaging.BitmapDecoder]::Create($fs, 'PreservePixelFormat', 'OnLoad')
        $f = $dec.Frames[0]
        return @{ W = $f.PixelWidth; H = $f.PixelHeight }
    } finally { $fs.Close() }
}

# source -> destination ; taille minimale exigee
$copies = @(
    @{ Src = 'youggydrome-logo-1024.png';   Dst = 'icon.png';            Min = $MIN },
    @{ Src = 'youggydrome-icon-512.png';    Dst = 'logo.png';            Min = 512  }
)

foreach ($c in $copies) {
    $src = Join-Path $design $c.Src
    if (-not (Test-Path $src)) { throw "Master introuvable : $src" }
    $d = Get-Dimensions $src
    # GARDE-FOU : c'est le defaut qu'on corrige ici. Si un master redevient plus petit
    # que la cible, les icones seraient molles sans que rien ne le signale. On refuse
    # plutot que de produire des assets degrades en silence.
    if ($d.W -lt $c.Min -or $d.H -lt $c.Min) {
        throw "Master trop petit : $($c.Src) fait $($d.W)x$($d.H), minimum $($c.Min). Regenerer depuis le SVG."
    }
    $dst = Join-Path $outDir $c.Dst
    Copy-Item $src $dst -Force
    Write-Host ("OK  {0,-30} -> {1,-22} {2}x{3}" -f $c.Src, $c.Dst, $d.W, $d.H)
}

# Premier plan de l'icone adaptative : la marque SEULE, sans la tuile sombre et sur fond
# transparent, recentree dans les 66 % centraux surs apres masquage Android. On le prend
# tel quel depuis son master ; le redecouper depuis le PNG a tuile carree redonnerait un
# carre dans le masque rond.
$fgMaster = Join-Path $design 'youggydrome-icon-foreground-1024.png'
if (Test-Path $fgMaster) {
    $d = Get-Dimensions $fgMaster
    if ($d.W -lt $MIN) { throw "Master premier plan trop petit : $($d.W)x$($d.H)" }
    Copy-Item $fgMaster (Join-Path $outDir 'icon_foreground.png') -Force
    Write-Host ("OK  {0,-30} -> {1,-22} {2}x{3}" -f 'youggydrome-icon-foreground-1024.png', 'icon_foreground.png', $d.W, $d.H)
} else {
    Write-Host "NOTE : $fgMaster absent, icon_foreground.png laisse en l'etat."
}

# Verification finale : un PNG entierement transparent est un echec silencieux.
# (Une version precedente de ce script, basee sur un rendu WPF, produisait exactement
# cela tout en sortant en code 0.)
foreach ($n in @('icon.png', 'icon_foreground.png', 'logo.png')) {
    $p = Join-Path $outDir $n
    if ((Get-Item $p).Length -lt 20000) {
        throw "$n ne fait que $((Get-Item $p).Length) octets : image probablement vide."
    }
}
Write-Host ""
Get-ChildItem $outDir -File | Where-Object { $_.Extension -in '.png', '.webp' } | Select-Object Name, Length