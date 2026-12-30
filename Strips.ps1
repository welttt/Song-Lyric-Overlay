# Animation category "Pita Miring": the whole line on several tilted strips, big and small.
# Loaded by LyricOverlay.ps1. Drawn on the same canvas as the collage animations.

# one strip = centre x, centre y, width, angle (in a 360 x 390 drawing that is scaled to the lyric area)
$script:stripLayouts = @{
    contoh = @( @(212, 52, 140, -11), @(155, 135, 188, 20), @(198, 278, 320, -33) )
    satu   = @( , @(180, 195, 340, -14) )
    tumpuk = @( @(175, 60, 240, -8), @(190, 140, 280, 7), @(170, 222, 300, -6), @(188, 310, 320, 8) )
}

function New-StripBrush([string]$hex) { New-Object System.Windows.Media.SolidColorBrush(ConvertTo-Color $hex) }

# very long lines are split in two near the middle, so the letters do not get tiny
function Split-StripText([string]$text) {
    if ($text.Length -le 34) { return $text }
    $half = [int]($text.Length / 2)
    $cut = $text.LastIndexOf(' ', $half)
    if ($cut -lt 1) { $cut = $text.IndexOf(' ', $half) }
    if ($cut -lt 1) { return $text }
    $text.Substring(0, $cut) + "`n" + $text.Substring($cut + 1)
}

function Start-StripAnim($target, $property, [double]$from, [double]$to, [int]$ms, [int]$delay, $ease) {
    $anim = New-Anim $from $to $ms $ease
    $anim.BeginTime = [TimeSpan]::FromMilliseconds($delay)
    $target.BeginAnimation($property, $anim)
}

# the words light up one after another, spread over the time the line is sung
function Set-StripWords($tb, [string]$line, [string]$ink, [string]$glow, [int]$delay) {
    $tb.Inlines.Clear()
    $total = [Math]::Max(1, $line.Length)
    $sung = 1000 * [Math]::Max(1.0, [Math]::Min(6.0, [double]$script:lineSecs * 0.85))
    $at = 0
    foreach ($part in [regex]::Split($line, '( |\n)')) {
        if ($part -eq "`n") { [void]$tb.Inlines.Add((New-Object System.Windows.Documents.LineBreak)) }
        elseif ($part) {
            $run = New-Object System.Windows.Documents.Run($part)
            $brush = New-StripBrush $ink
            $brush.Opacity = 0.38
            $run.Foreground = $brush
            [void]$tb.Inlines.Add($run)
            if ($part -ne ' ') {
                $start = [int]($delay + $sung * $at / $total)
                Start-StripAnim $brush ([System.Windows.Media.Brush]::OpacityProperty) 0.38 1 220 $start $null
                if ($glow) {
                    $color = New-Object System.Windows.Media.Animation.ColorAnimation((ConvertTo-Color $glow), (New-Object System.Windows.Duration([TimeSpan]::FromMilliseconds(220))))
                    $color.BeginTime = [TimeSpan]::FromMilliseconds($start)
                    $brush.BeginAnimation([System.Windows.Media.SolidColorBrush]::ColorProperty, $color)
                }
            }
        }
        $at += $part.Length
    }
}

function Build-Strips([string]$text, $spec) {
    $collage.Children.Clear()
    if (-not $text.Trim()) { return }
    $kind = [string]$spec['strips']
    $look = [string]$spec['look']
    $enter = [string]$spec['enter']
    $speed = [Math]::Max(0.2, [double]$cfg.speed / 100)

    $areaW = [Math]::Max([double]100, $window.Width - 60)
    $areaH = [Math]::Max([double]80, $window.Height - 100)
    $collage.Width = $areaW; $collage.Height = $areaH

    $board = New-Object System.Windows.Controls.Canvas
    $board.Width = 360; $board.Height = 390
    $view = New-Object System.Windows.Controls.Viewbox
    $view.Width = $areaW; $view.Height = $areaH
    $view.Child = $board
    [void]$collage.Children.Add($view)

    if ($kind -eq 'gambar') { Add-DrawText $board $text.Trim() $look $speed; return }
    if ($kind -eq 'kata') { Add-DropWords $board $text.Trim() $speed; return }
    if ($kind -eq 'baris') { Add-DropLines $board $text.Trim() $speed; return }

    # assigned inside the branches: "$x = if ..." would unwrap a layout that has only one strip
    if ($kind -eq 'acak') { $layout = $script:stripLayouts['contoh'] } else { $layout = $script:stripLayouts[$kind] }
    $line = Split-StripText $text.Trim()
    $i = 0
    foreach ($slot in $layout) {
        $cx = [double]$slot[0]; $cy = [double]$slot[1]; $width = [double]$slot[2]; $angle = [double]$slot[3]
        if ($kind -eq 'acak') { $angle = $rand.Next(-30, 31); $cx += $rand.Next(-20, 21); $cy += $rand.Next(-12, 13) }

        $back = '#FF575757'; $ink = '#FFFFFFFF'
        if ($look -eq 'terang') { $back = '#FFF4F4F4'; $ink = '#FF151515' }
        elseif ($look -eq 'warna') {
            $back = @('#FFE63963', '#FF2F6BFF', '#FF7C3AED', '#FF0E9F6E')[$i % 4]
        }
        elseif ($look -eq 'kaca') { $back = '#66101018' }
        elseif ($look -eq 'sinema') { $back = '#F20B0B0D' }
        elseif ($look -eq 'neon') { $back = '#F0100A22' }
        $glow = ''
        if ($look -eq 'sinema') { $glow = '#FFFFD33D' }
        elseif ($look -eq 'neon') { $glow = @('#FF3DF5FF', '#FFFF4FD8', '#FF9DFF5C', '#FFFFD33D')[$i % 4] }

        $tb = New-Object System.Windows.Controls.TextBlock
        $family = $main.FontFamily
        if ($look -eq 'sinema' -and $fontMap.Contains('Bebas Neue')) { $family = $fontMap['Bebas Neue'] }
        $tb.FontFamily = $family; $tb.FontStyle = $main.FontStyle; $tb.FontWeight = $main.FontWeight
        $tb.TextAlignment = 'Center'
        $tb.Text = $line
        $tb.Foreground = New-StripBrush $ink
        # measure at size 100, then pick the size that makes the strip exactly $width wide
        $tb.FontSize = 100
        $tb.Measure((New-Object System.Windows.Size([double]::PositiveInfinity, [double]::PositiveInfinity)))
        $font = 100 * $width / ($tb.DesiredSize.Width + 70)
        $font = [Math]::Max(6, [Math]::Min(64, $font))
        $tb.FontSize = $font
        $tb.Margin = New-Object System.Windows.Thickness(($font * 0.35), ($font * 0.45), ($font * 0.35), ($font * 0.45))

        # a strip = soft shadow underneath, then the face with the text (the shadow effect never blurs the letters)
        $radius = New-Object System.Windows.CornerRadius($font * 0.22)
        $shadow = New-Object System.Windows.Controls.Border
        $shadow.Background = New-StripBrush $(if ($look -eq 'kaca') { '#22000000' } else { $back })
        $shadow.CornerRadius = $radius
        $fx = New-Object System.Windows.Media.Effects.DropShadowEffect
        $fx.RenderingBias = 'Performance'; $fx.BlurRadius = 18; $fx.ShadowDepth = 7; $fx.Direction = 270; $fx.Opacity = 0.45
        if ($look -eq 'neon') { $fx.Color = ConvertTo-Color $glow; $fx.ShadowDepth = 0; $fx.BlurRadius = 24; $fx.Opacity = 0.9 }
        $shadow.Effect = $fx

        $face = New-Object System.Windows.Controls.Border
        $face.Background = New-StripBrush $back
        $face.CornerRadius = $radius
        if ($look -in 'kaca', 'neon', 'sinema') {
            $face.BorderBrush = New-StripBrush $(if ($glow) { $glow } else { '#80FFFFFF' })
            $edge = if ($look -eq 'sinema') { New-Object System.Windows.Thickness(($font * 0.2), 0, 0, 0) } else { New-Object System.Windows.Thickness(1.5) }
            $face.BorderThickness = $edge
        }
        $face.Child = $tb

        $strip = New-Object System.Windows.Controls.Grid
        $strip.Width = $width
        [void]$strip.Children.Add($shadow)
        [void]$strip.Children.Add($face)
        $strip.Measure((New-Object System.Windows.Size($width, [double]::PositiveInfinity)))
        [System.Windows.Controls.Canvas]::SetLeft($strip, $cx - $width / 2)
        [System.Windows.Controls.Canvas]::SetTop($strip, $cy - $strip.DesiredSize.Height / 2)

        $scale = New-Object System.Windows.Media.ScaleTransform
        $turn = New-Object System.Windows.Media.RotateTransform($angle)
        $shift = New-Object System.Windows.Media.TranslateTransform
        $chain = New-Object System.Windows.Media.TransformGroup
        foreach ($t in $scale, $turn, $shift) { [void]$chain.Children.Add($t) }
        $strip.RenderTransformOrigin = New-Object System.Windows.Point(0.5, 0.5)
        $strip.RenderTransform = $chain
        [void]$board.Children.Add($strip)

        $delay = [int]($i * 130 / $speed)
        $ms = [int](520 / $speed)
        $ease = $script:easeSet['back']
        Set-StripWords $tb $line $ink $glow ($delay + [int]($ms * 0.5))
        $float = New-Object System.Windows.Media.Animation.DoubleAnimation(-3, 3, (New-Object System.Windows.Duration([TimeSpan]::FromMilliseconds(1700 + 260 * $i))))
        $float.AutoReverse = $true
        $float.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
        $float.EasingFunction = $script:easeSet['sine']
        [System.Windows.Media.Animation.Timeline]::SetDesiredFrameRate($float, 30)
        $shift.BeginAnimation([System.Windows.Media.TranslateTransform]::YProperty, $float)
        $strip.Opacity = 0
        Start-StripAnim $strip ([System.Windows.UIElement]::OpacityProperty) 0 1 ([int](200 / $speed)) $delay $null
        if ($enter -eq 'terbang') {
            $side = if ($i % 2) { 420 } else { -420 }
            $shift.X = $side
            Start-StripAnim $shift ([System.Windows.Media.TranslateTransform]::XProperty) $side 0 $ms $delay $ease
        } elseif ($enter -eq 'stempel') {
            foreach ($p in ([System.Windows.Media.ScaleTransform]::ScaleXProperty), ([System.Windows.Media.ScaleTransform]::ScaleYProperty)) {
                Start-StripAnim $scale $p 2.2 1 ([int](320 / $speed)) $delay $script:easeSet['cubicIn']
            }
        } else {
            foreach ($p in ([System.Windows.Media.ScaleTransform]::ScaleXProperty), ([System.Windows.Media.ScaleTransform]::ScaleYProperty)) {
                Start-StripAnim $scale $p 0.3 1 $ms $delay $ease
            }
            Start-StripAnim $turn ([System.Windows.Media.RotateTransform]::AngleProperty) 0 $angle $ms $delay $ease
        }
        $i++
    }
}

# ---------- "Jatuh Urut": what is not sung yet waits above and falls down in order ----------
function New-DropChip([string]$text, [double]$font, [string]$back, [string]$ink) {
    $tb = New-Object System.Windows.Controls.TextBlock
    $tb.FontFamily = $main.FontFamily; $tb.FontStyle = $main.FontStyle; $tb.FontWeight = $main.FontWeight
    $tb.FontSize = $font; $tb.Text = $text
    $tb.Foreground = New-StripBrush $ink
    $chip = New-Object System.Windows.Controls.Border
    $chip.Background = New-StripBrush $back
    $chip.CornerRadius = New-Object System.Windows.CornerRadius($font * 0.25)
    $chip.Padding = New-Object System.Windows.Thickness(($font * 0.3), ($font * 0.15), ($font * 0.3), ($font * 0.15))
    $chip.Child = $tb
    $chip.Measure((New-Object System.Windows.Size([double]::PositiveInfinity, [double]::PositiveInfinity)))
    $chip
}

# every word waits in the upper half and drops to the same place in the lower half when it is sung
function Add-DropWords($board, [string]$text, [double]$speed) {
    $words = @($text -split '\s+' | Where-Object { $_ })
    if ($words.Count -eq 0) { return }
    $gap = 6.0
    # the largest letters that still fit into half of the drawing
    $font = 40.0
    while ($true) {
        $chips = @(foreach ($w in $words) { New-DropChip $w $font '#FF575757' '#FFFFFFFF' })
        $rows = @(); $row = @(); $used = 0.0; $widest = 0.0
        foreach ($c in $chips) {
            $cw = $c.DesiredSize.Width
            $widest = [Math]::Max($widest, $cw)
            if ($row.Count -gt 0 -and $used + $gap + $cw -gt 340) {
                $rows += , @{ chips = $row; width = $used }
                $row = @(); $used = 0.0
            }
            $used += $(if ($row.Count -gt 0) { $gap } else { 0 }) + $cw
            $row += $c
        }
        $rows += , @{ chips = $row; width = $used }
        $rowH = $chips[0].DesiredSize.Height + $gap
        if (($rows.Count * $rowH -le 175 -and $widest -le 340) -or $font -le 9) { break }
        $font -= 2
    }

    $sung = 1000 * [Math]::Max(0.5, [Math]::Min(6.0, [double]$script:lineSecs * 0.9))
    $total = [Math]::Max(1, ($words -join ' ').Length)
    $dy = 195.0
    $at = 0; $i = 0; $y = 205.0
    foreach ($r in $rows) {
        $x = (360 - $r.width) / 2
        foreach ($chip in $r.chips) {
            [System.Windows.Controls.Canvas]::SetLeft($chip, $x)
            [System.Windows.Controls.Canvas]::SetTop($chip, $y)
            $angle = @(-5, 3, -2, 5)[$i % 4]
            $turn = New-Object System.Windows.Media.RotateTransform(0)
            $shift = New-Object System.Windows.Media.TranslateTransform(0, (-$dy))
            $chain = New-Object System.Windows.Media.TransformGroup
            [void]$chain.Children.Add($turn); [void]$chain.Children.Add($shift)
            $chip.RenderTransformOrigin = New-Object System.Windows.Point(0.5, 0.5)
            $chip.RenderTransform = $chain
            $chip.Opacity = 0.35
            [void]$board.Children.Add($chip)

            $start = [int]($sung * $at / $total)
            $ms = [int](480 / $speed)
            Start-StripAnim $shift ([System.Windows.Media.TranslateTransform]::YProperty) (-$dy) 0 $ms $start $script:easeSet['bounce']
            Start-StripAnim $turn ([System.Windows.Media.RotateTransform]::AngleProperty) 0 $angle $ms $start $script:easeSet['back']
            Start-StripAnim $chip ([System.Windows.UIElement]::OpacityProperty) 0.35 1 120 $start $null

            $at += ([string]$chip.Child.Text).Length + 1
            $x += $chip.DesiredSize.Width + $gap
            $i++
        }
        $y += $rowH
    }
}

# the current line has fallen to the bottom, the next three lines wait above it in order
function Add-DropLines($board, [string]$text, [double]$speed) {
    if ($script:fromSong) {
        $waiting = @(for ($k = 1; $k -le 3; $k++) {
            $n = $script:index + $k
            if ($n -ge 0 -and $n -lt $script:texts.Length) { Convert-Case ([string]$script:texts[$n]) }
        })
    } else {
        $waiting = @('baris berikutnya', 'lalu baris ini', 'dan yang ini')
    }
    $lines = @($text) + $waiting
    $slotY = 310.0, 200.0, 125.0, 55.0
    $alpha = 1.0, 0.6, 0.42, 0.28
    $tilt = -4, 2, -2, 2
    for ($k = 0; $k -lt $lines.Count; $k++) {
        $line = ([string]$lines[$k]).Trim()
        if (-not $line) { continue }
        $line = Split-StripText $line
        $font = if ($k -eq 0) { 30.0 } else { 20.0 }
        while ($true) {
            $chip = New-DropChip $line $font '#FF575757' '#FFFFFFFF'
            if ($chip.DesiredSize.Width -le 340 -or $font -le 8) { break }
            $font -= 1
        }
        $chip.Child.TextAlignment = 'Center'
        [System.Windows.Controls.Canvas]::SetLeft($chip, (360 - $chip.DesiredSize.Width) / 2)
        [System.Windows.Controls.Canvas]::SetTop($chip, $slotY[$k] - $chip.DesiredSize.Height / 2)
        # start one slot higher than the resting place
        $from = if ($k -lt 3) { $slotY[$k + 1] - $slotY[$k] } else { -50.0 }
        $shift = New-Object System.Windows.Media.TranslateTransform
        $turn = New-Object System.Windows.Media.RotateTransform($tilt[$k])
        $chain = New-Object System.Windows.Media.TransformGroup
        [void]$chain.Children.Add($turn); [void]$chain.Children.Add($shift)
        $chip.RenderTransformOrigin = New-Object System.Windows.Point(0.5, 0.5)
        $chip.RenderTransform = $chain
        [void]$board.Children.Add($chip)
        $ease = if ($k -eq 0) { $script:easeSet['bounce'] } else { $script:easeSet['cubicOut'] }
        Start-StripAnim $shift ([System.Windows.Media.TranslateTransform]::YProperty) $from 0 ([int](520 / $speed)) 0 $ease
        $old = if ($k -lt 3) { $alpha[$k + 1] } else { 0.0 }
        Start-StripAnim $chip ([System.Windows.UIElement]::OpacityProperty) $old $alpha[$k] ([int](300 / $speed)) 0 $null
    }
}

# ---------- "Menggambar": the line is drawn stroke by stroke, a pencil follows, then each letter is filled ----------
function Add-DrawText($board, [string]$text, [string]$look, [double]$speed) {
    $words = @($text -split '\s+' | Where-Object { $_ })
    if ($words.Count -eq 0) { return }
    $face = New-Object System.Windows.Media.Typeface($main.FontFamily, $main.FontStyle, $main.FontWeight, [System.Windows.FontStretches]::Normal)
    $culture = [System.Globalization.CultureInfo]::CurrentUICulture
    $font = 46.0
    while ($true) {
        $rows = @(); $row = ''; $widest = 0.0
        foreach ($w in $words) {
            $try = ($row + ' ' + $w).Trim()
            $m = New-Object System.Windows.Media.FormattedText($try, $culture, [System.Windows.FlowDirection]::LeftToRight, $face, $font, [System.Windows.Media.Brushes]::White)
            if ($row -and $m.Width -gt 320) { $rows += $row; $row = $w } else { $row = $try }
            $one = New-Object System.Windows.Media.FormattedText($w, $culture, [System.Windows.FlowDirection]::LeftToRight, $face, $font, [System.Windows.Media.Brushes]::White)
            $widest = [Math]::Max($widest, $one.Width)
        }
        $rows += $row
        $rowH = $font * 1.35
        if (($rows.Count * $rowH -le 300 -and $widest -le 320) -or $font -le 12) { break }
        $font -= 2
    }

    $back = ''; $ink = '#FFFFFFFF'; $tool = '#FFFFC93C'
    if ($look -eq 'pensil') { $back = '#FFF7F3E8'; $ink = '#FF2B2B2B' }
    elseif ($look -eq 'kapur') { $back = '#FF1F3B30'; $ink = '#FFF2F2EA'; $tool = '#FFF2F2EA' }
    elseif ($look -eq 'spidol') { $back = '#FFFFFFFF'; $tool = '#FF444444' }

    $top = (390 - $rows.Count * $rowH) / 2
    if ($back) {
        $paper = New-Object System.Windows.Controls.Border
        $paper.Width = 360; $paper.Height = $rows.Count * $rowH + 40
        $paper.CornerRadius = New-Object System.Windows.CornerRadius(14)
        $paper.Background = New-StripBrush $back
        [System.Windows.Controls.Canvas]::SetTop($paper, $top - 20)
        [void]$board.Children.Add($paper)
    }

    # one entry per outline (a letter can have several), in writing order
    $strokes = @(); $letters = @(); $total = 0.0; $rowIndex = 0; $wordIndex = 0
    foreach ($r in $rows) {
        $full = New-Object System.Windows.Media.FormattedText($r, $culture, [System.Windows.FlowDirection]::LeftToRight, $face, $font, [System.Windows.Media.Brushes]::White)
        $left = (360 - $full.Width) / 2
        $y = $top + $rowIndex * $rowH
        for ($i = 0; $i -lt $r.Length; $i++) {
            if ($r[$i] -eq ' ') { $wordIndex++; continue }
            $before = New-Object System.Windows.Media.FormattedText($r.Substring(0, $i), $culture, [System.Windows.FlowDirection]::LeftToRight, $face, $font, [System.Windows.Media.Brushes]::White)
            $one = New-Object System.Windows.Media.FormattedText([string]$r[$i], $culture, [System.Windows.FlowDirection]::LeftToRight, $face, $font, [System.Windows.Media.Brushes]::White)
            $geometry = $one.BuildGeometry((New-Object System.Windows.Point(($left + $before.WidthIncludingTrailingWhitespace), $y)))
            if ($null -eq $geometry) { continue }
            $color = $ink
            if ($look -eq 'spidol') { $color = @('#FFE63946', '#FF1D4ED8', '#FF15803D', '#FF7C3AED', '#FFEA580C')[$wordIndex % 5] }
            $first = $strokes.Count
            foreach ($figure in $geometry.GetFlattenedPathGeometry().Figures) {
                $points = New-Object System.Collections.ArrayList
                [void]$points.Add($figure.StartPoint)
                foreach ($segment in $figure.Segments) {
                    if ($segment -is [System.Windows.Media.PolyLineSegment]) { foreach ($p in $segment.Points) { [void]$points.Add($p) } }
                    elseif ($segment -is [System.Windows.Media.LineSegment]) { [void]$points.Add($segment.Point) }
                }
                [void]$points.Add($figure.StartPoint)
                $length = 0.0
                for ($k = 1; $k -lt $points.Count; $k++) {
                    $length += [Math]::Sqrt([Math]::Pow($points[$k].X - $points[$k - 1].X, 2) + [Math]::Pow($points[$k].Y - $points[$k - 1].Y, 2))
                }
                if ($length -lt 1) { continue }
                $line = New-Object System.Windows.Media.PolyLineSegment
                for ($k = 1; $k -lt $points.Count; $k++) { $line.Points.Add($points[$k]) }
                $outline = New-Object System.Windows.Media.PathFigure
                $outline.StartPoint = $points[0]
                $outline.Segments.Add($line)
                $shape = New-Object System.Windows.Media.PathGeometry
                $shape.Figures.Add($outline)
                $strokes += @{ shape = $shape; points = $points; length = $length; color = $color; from = $total }
                $total += $length
            }
            if ($strokes.Count -gt $first) { $letters += @{ geometry = $geometry; color = $color; done = $total } }
        }
        $wordIndex++
        $rowIndex++
    }
    if ($total -le 0) { return }

    $duration = 1000 * [Math]::Max(1.0, [Math]::Min(6.0, [double]$script:lineSecs * 0.85)) / $speed
    $perUnit = $duration / $total
    $thick = [Math]::Max(0.9, $font * 0.035)

    foreach ($l in $letters) {
        $fill = New-Object System.Windows.Shapes.Path
        $fill.Data = $l.geometry
        $fill.Fill = New-StripBrush $l.color
        $fill.Opacity = 0
        [void]$board.Children.Add($fill)
        Start-StripAnim $fill ([System.Windows.UIElement]::OpacityProperty) 0 1 260 ([int]($l.done * $perUnit)) $null
    }

    $pathX = New-Object System.Windows.Media.Animation.DoubleAnimationUsingKeyFrames
    $pathY = New-Object System.Windows.Media.Animation.DoubleAnimationUsingKeyFrames
    foreach ($s in $strokes) {
        $path = New-Object System.Windows.Shapes.Path
        $path.Data = $s.shape
        $path.Stroke = New-StripBrush $s.color
        $path.StrokeThickness = $thick
        # one dash as long as the outline, pulled into view while it is drawn (units = stroke thickness)
        $dash = $s.length / $thick + 1
        $dashes = New-Object System.Windows.Media.DoubleCollection
        $dashes.Add($dash); $dashes.Add($dash + 2)
        $path.StrokeDashArray = $dashes
        $path.StrokeDashOffset = $dash
        [void]$board.Children.Add($path)
        $start = [int]($s.from * $perUnit)
        $ms = [int][Math]::Max(1, $s.length * $perUnit)
        $draw = New-Object System.Windows.Media.Animation.DoubleAnimation($dash, 0, (New-Object System.Windows.Duration([TimeSpan]::FromMilliseconds($ms))))
        $draw.BeginTime = [TimeSpan]::FromMilliseconds($start)
        $path.BeginAnimation([System.Windows.Shapes.Shape]::StrokeDashOffsetProperty, $draw)

        $walked = 0.0; $marked = -10.0
        for ($k = 0; $k -lt $s.points.Count; $k++) {
            $pt = $s.points[$k]
            if ($k -gt 0) { $walked += [Math]::Sqrt([Math]::Pow($pt.X - $s.points[$k - 1].X, 2) + [Math]::Pow($pt.Y - $s.points[$k - 1].Y, 2)) }
            if ($walked - $marked -lt 4 -and $k -lt $s.points.Count - 1) { continue }
            $marked = $walked
            $when = [System.Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::FromMilliseconds(($s.from + $walked) * $perUnit))
            [void]$pathX.KeyFrames.Add((New-Object System.Windows.Media.Animation.LinearDoubleKeyFrame($pt.X, $when)))
            [void]$pathY.KeyFrames.Add((New-Object System.Windows.Media.Animation.LinearDoubleKeyFrame($pt.Y, $when)))
        }
    }

    # the pencil: its tip is at 0,0
    $pencil = New-Object System.Windows.Shapes.Path
    $pencil.Data = [System.Windows.Media.Geometry]::Parse('M0,0 L5,-13 L27,-35 L35,-27 L13,-5 Z M5,-13 L13,-5')
    $pencil.Fill = New-StripBrush $tool
    $pencil.Stroke = New-StripBrush '#FF222222'
    $pencil.StrokeThickness = 1.2
    [void]$board.Children.Add($pencil)
    $pencil.BeginAnimation([System.Windows.Controls.Canvas]::LeftProperty, $pathX)
    $pencil.BeginAnimation([System.Windows.Controls.Canvas]::TopProperty, $pathY)
    Start-StripAnim $pencil ([System.Windows.UIElement]::OpacityProperty) 1 0 250 ([int]$duration) $null
}
