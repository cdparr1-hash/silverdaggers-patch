# Draws the Silver Daggers "SD" icon (silver letters on a dark shield ring) and writes SilverDaggers.ico (PNG entries).
param([string]$Out = "$PSScriptRoot\SilverDaggers.ico", [string]$Preview = "$PSScriptRoot\SilverDaggers-icon.png")
Add-Type -AssemblyName System.Drawing
function New-Frame([int]$s) {
    $b = New-Object Drawing.Bitmap $s, $s, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($b)
    $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'; $g.InterpolationMode = 'HighQualityBicubic'
    $m = [single]($s * 0.03); $d = [single]($s - 2 * $m)
    $rect = New-Object Drawing.RectangleF $m, $m, $d, $d
    # dark disc
    $bg = New-Object Drawing.Drawing2D.LinearGradientBrush $rect, ([Drawing.Color]::FromArgb(255, 44, 50, 64)), ([Drawing.Color]::FromArgb(255, 12, 14, 20)), 90
    $g.FillEllipse($bg, $rect)
    # silver ring
    $rw = [single][Math]::Max(1.5, $s * 0.07)
    $ringRect = New-Object Drawing.RectangleF ($m + $rw / 2), ($m + $rw / 2), ($d - $rw), ($d - $rw)
    $silver = New-Object Drawing.Drawing2D.LinearGradientBrush $rect, ([Drawing.Color]::FromArgb(255, 250, 251, 253)), ([Drawing.Color]::FromArgb(255, 128, 134, 146)), 60
    $pen = New-Object Drawing.Pen $silver, $rw
    $g.DrawEllipse($pen, $ringRect)
    # SD letters with a silver gradient
    $path = New-Object Drawing.Drawing2D.GraphicsPath
    $fam = New-Object Drawing.FontFamily 'Georgia'
    $em = [single]($s * 0.50)
    $fmt = New-Object Drawing.StringFormat; $fmt.Alignment = 'Center'; $fmt.LineAlignment = 'Center'
    $path.AddString('SD', $fam, [int][Drawing.FontStyle]::Bold, $em, (New-Object Drawing.RectangleF 0, ([single]($s * 0.03)), $s, $s), $fmt)
    $txt = New-Object Drawing.Drawing2D.LinearGradientBrush $rect, ([Drawing.Color]::FromArgb(255, 255, 255, 255)), ([Drawing.Color]::FromArgb(255, 150, 156, 168)), 90
    if ($s -ge 32) { $g.DrawPath((New-Object Drawing.Pen ([Drawing.Color]::FromArgb(200, 0, 0, 0)), ([single]($s * 0.03))), $path) }
    $g.FillPath($txt, $path)
    $g.Dispose()
    $ms = New-Object IO.MemoryStream; $b.Save($ms, [Drawing.Imaging.ImageFormat]::Png)
    if ($s -eq 256) { $b.Save($Preview, [Drawing.Imaging.ImageFormat]::Png) }
    $b.Dispose(); , $ms.ToArray()
}
$sizes = 16, 24, 32, 48, 64, 128, 256
$frames = $sizes | ForEach-Object { , (New-Frame $_) }
$fs = [IO.File]::Create($Out); $w = New-Object IO.BinaryWriter $fs
$w.Write([uint16]0); $w.Write([uint16]1); $w.Write([uint16]$sizes.Count)
$off = 6 + 16 * $sizes.Count
for ($i = 0; $i -lt $sizes.Count; $i++) {
    $s = $sizes[$i]; $len = $frames[$i].Length
    $w.Write([byte]($s % 256)); $w.Write([byte]($s % 256)); $w.Write([byte]0); $w.Write([byte]0)
    $w.Write([uint16]1); $w.Write([uint16]32); $w.Write([uint32]$len); $w.Write([uint32]$off); $off += $len
}
foreach ($f in $frames) { $w.Write($f) }
$w.Close(); "wrote $Out"
