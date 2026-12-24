# =============================================================================
#  gerar_icone.ps1 — generates TimestampSync.ico (clock + "=" badge)
#
#  Version 1.6.0 — 2026-10-18
#
#  Features:
#    * Draws the icon at 16, 20, 24, 32, 40, 48, 64 and 256 px, with geometry
#      tuned for legibility at 16 px (thick ring, "L"-shaped hands, "=" bars
#      snapped to whole pixels); hour ticks only from 32 px up.
#    * Packs every size as a PNG entry into a single .ico file.
#    * Writes the individual PNGs and a preview sheet (enlarged small sizes on
#      light and dark backgrounds) to the "icon" folder next to this script.
#
#  Usage:  pwsh -File gerar_icone-1.6.0-20261018.ps1 -outputPath C:\short\path\TimestampSync.ico
#  Note:   GDI+ cannot save to very long paths — run it from a short folder.
# =============================================================================
param([string]$outputPath)
Add-Type -AssemblyName System.Drawing
$navyColor  = [Drawing.Color]::FromArgb(255, 0x1F, 0x3A, 0x5F)
$faceColor  = [Drawing.Color]::FromArgb(255, 0xF4, 0xF8, 0xFC)
$greenColor = [Drawing.Color]::FromArgb(255, 0x1E, 0x9E, 0x4A)
$whiteColor = [Drawing.Color]::White
$iconFolder = Join-Path $PSScriptRoot 'icon'
New-Item -ItemType Directory $iconFolder -Force | Out-Null

# Desenha o ícone num bitmap quadrado de $pixelSize px (geometria definida numa grade de 16 unidades).
function Draw-Icon([int]$pixelSize) {
  $bitmap = New-Object Drawing.Bitmap $pixelSize, $pixelSize, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $graphics = [Drawing.Graphics]::FromImage($bitmap)
  $graphics.SmoothingMode = 'AntiAlias'; $graphics.PixelOffsetMode = 'HighQuality'
  $unit = $pixelSize / 16.0
  $scaledWidth = { param($units, $minimumPixels) [Math]::Max($units * $unit, $minimumPixels) }
  # --- relógio (canto superior esquerdo): face clara, aro grosso
  $ringWidth = & $scaledWidth 1.6 1.4
  $centerX = 6.5 * $unit; $centerY = 6.5 * $unit; $radius = 6.0 * $unit
  $graphics.FillEllipse((New-Object Drawing.SolidBrush $faceColor), $centerX - $radius, $centerY - $radius, 2 * $radius, 2 * $radius)
  $ringPen = New-Object Drawing.Pen $navyColor, $ringWidth
  $graphics.DrawEllipse($ringPen, $centerX - $radius + $ringWidth / 2, $centerY - $radius + $ringWidth / 2, 2 * $radius - $ringWidth, 2 * $radius - $ringWidth)
  # marcas das 6h e 9h só em tamanhos maiores (12h e 3h coincidem com os ponteiros)
  if ($pixelSize -ge 32) {
    $tickPen = New-Object Drawing.Pen $navyColor, (0.9 * $unit); $tickPen.StartCap = 'Round'; $tickPen.EndCap = 'Round'
    foreach ($angleDegrees in 180, 270) {
      $angleRadians = $angleDegrees * [Math]::PI / 180
      $outerRadius = $radius - $ringWidth - 0.5 * $unit; $innerRadius = $outerRadius - 1.0 * $unit
      $graphics.DrawLine($tickPen, $centerX + $outerRadius * [Math]::Sin($angleRadians), $centerY - $outerRadius * [Math]::Cos($angleRadians), $centerX + $innerRadius * [Math]::Sin($angleRadians), $centerY - $innerRadius * [Math]::Cos($angleRadians))
    }
  }
  # ponteiros: minuto -> 12, hora -> 3 (forma em "L", legível em 16 px)
  $handPen = New-Object Drawing.Pen $navyColor, (& $scaledWidth 1.5 1.3); $handPen.StartCap = 'Round'; $handPen.EndCap = 'Round'
  $graphics.DrawLine($handPen, $centerX, $centerY, $centerX, $centerY - 3.6 * $unit)
  $graphics.DrawLine($handPen, $centerX, $centerY, $centerX + 2.6 * $unit, $centerY)
  # --- selo "=" (canto inferior direito), com contorno branco separando do relógio
  $badgeX = 11.4 * $unit; $badgeY = 11.4 * $unit; $badgeRadius = 3.7 * $unit; $haloWidth = & $scaledWidth 0.7 0.7
  $graphics.FillEllipse((New-Object Drawing.SolidBrush $whiteColor), $badgeX - $badgeRadius - $haloWidth, $badgeY - $badgeRadius - $haloWidth, 2 * ($badgeRadius + $haloWidth), 2 * ($badgeRadius + $haloWidth))
  $graphics.FillEllipse((New-Object Drawing.SolidBrush $greenColor), $badgeX - $badgeRadius, $badgeY - $badgeRadius, 2 * $badgeRadius, 2 * $badgeRadius)
  # barras do "=" alinhadas a pixels inteiros
  $graphics.SmoothingMode = 'None'; $graphics.PixelOffsetMode = 'Half'
  $barWidth = [Math]::Round(4.4 * $unit); $barHeight = [Math]::Max(1, [Math]::Round(1.0 * $unit)); $barGap = [Math]::Max(1, [Math]::Round(1.0 * $unit))
  $barLeft = [Math]::Round($badgeX - $barWidth / 2); $barTop = [Math]::Round($badgeY - $barGap / 2 - $barHeight)
  $whiteBrush = New-Object Drawing.SolidBrush $whiteColor
  $graphics.FillRectangle($whiteBrush, $barLeft, $barTop, $barWidth, $barHeight)
  $graphics.FillRectangle($whiteBrush, $barLeft, $barTop + $barHeight + $barGap, $barWidth, $barHeight)
  $graphics.Dispose()
  return $bitmap
}

# --- desenha todos os tamanhos e guarda cada um como PNG
$iconSizes = 16, 20, 24, 32, 40, 48, 64, 256
$pngImages = @()
foreach ($iconSize in $iconSizes) {
  $iconBitmap = Draw-Icon $iconSize
  $pngStream = New-Object IO.MemoryStream
  $iconBitmap.Save($pngStream, [Drawing.Imaging.ImageFormat]::Png)
  $pngImages += ,($pngStream.ToArray())
  $iconBitmap.Save((Join-Path $iconFolder "$iconSize.png"), [Drawing.Imaging.ImageFormat]::Png)
}

# --- monta o .ico (cabeçalho ICONDIR + uma ICONDIRENTRY por tamanho + dados PNG)
$icoStream = [IO.File]::Create($outputPath); $icoWriter = New-Object IO.BinaryWriter $icoStream
$icoWriter.Write([UInt16]0); $icoWriter.Write([UInt16]1); $icoWriter.Write([UInt16]$iconSizes.Count)
$dataOffset = 6 + 16 * $iconSizes.Count
for ($entryIndex = 0; $entryIndex -lt $iconSizes.Count; $entryIndex++) {
  $iconSize = $iconSizes[$entryIndex]; $pngData = $pngImages[$entryIndex]
  $sizeByte = if ($iconSize -ge 256) { 0 } else { $iconSize }   # 0 significa 256 no formato ICO
  $icoWriter.Write([byte]$sizeByte); $icoWriter.Write([byte]$sizeByte)
  $icoWriter.Write([byte]0); $icoWriter.Write([byte]0); $icoWriter.Write([UInt16]1); $icoWriter.Write([UInt16]32)
  $icoWriter.Write([UInt32]$pngData.Length); $icoWriter.Write([UInt32]$dataOffset); $dataOffset += $pngData.Length
}
foreach ($pngData in $pngImages) { $icoWriter.Write($pngData) }
$icoWriter.Close()

# --- prévia: 16/24/32/48 ampliados (vizinho mais próximo) e em tamanho real + 256, em fundo claro e escuro
$previewSheet = New-Object Drawing.Bitmap 1000, 560
$previewGraphics = [Drawing.Graphics]::FromImage($previewSheet)
$previewGraphics.InterpolationMode = 'NearestNeighbor'; $previewGraphics.PixelOffsetMode = 'Half'
$previewGraphics.FillRectangle((New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(245, 245, 245))), 0, 0, 1000, 280)
$previewGraphics.FillRectangle((New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(32, 32, 32))), 0, 280, 1000, 280)
foreach ($rowTop in 0, 280) {
  $columnLeft = 10
  foreach ($previewSize in 16, 24, 32, 48) {
    $previewImage = [Drawing.Image]::FromFile((Join-Path $iconFolder "$previewSize.png"))
    $previewGraphics.DrawImage($previewImage, $columnLeft, $rowTop + 10, 128, 128)
    $previewGraphics.DrawImage($previewImage, $columnLeft, $rowTop + 150, $previewSize, $previewSize)
    $previewImage.Dispose(); $columnLeft += 140
  }
  $previewImage = [Drawing.Image]::FromFile((Join-Path $iconFolder '256.png'))
  $previewGraphics.DrawImage($previewImage, 720, $rowTop + 12, 256, 256); $previewImage.Dispose()
}
$previewGraphics.Dispose(); $previewSheet.Save((Join-Path $iconFolder 'preview.png'))
