# Animation category "Adobe Illustrator": the line is made as if someone is editing it in a vector editor.
# Loaded by LyricOverlay.ps1. Drawn on the same canvas as the collage animations.
# 'ai' = what happens (pen, select, scale, color, outline, mix); 'win' = inside an editor window.
# Everything is scheduled once per line with WPF animations (no extra timer).

$script:aiKinds = 'pen', 'select', 'scale', 'color', 'outline'
$script:aiTurn = -1
$script:aiBlue = '#FF2F8CFF'
$script:aiMagenta = '#FFFF2FD0'

# everything that can be reused is kept between lines, so a new line costs as little as possible
$script:aiBrushes = @{}
$script:aiWidths = @{}     # word widths at size 100 (width grows linearly with the size)
$script:aiShapes = @{}     # word outlines and their anchor points
$script:aiChrome = @{}     # the editor window, built once per active tool
$script:aiInv = [System.Globalization.CultureInfo]::InvariantCulture

function New-AiBrush([string]$hex) {
    $b = $script:aiBrushes[$hex]
    if ($null -eq $b) {
        $b = New-Object System.Windows.Media.SolidColorBrush(ConvertTo-Color $hex)
        $b.Freeze()
        $script:aiBrushes[$hex] = $b
    }
    $b
}
function New-AiPoint([double]$x, [double]$y) { New-Object System.Windows.Point($x, $y) }
function New-AiRect([double]$x, [double]$y, [double]$w, [double]$h) { New-Object System.Windows.Rect($x, $y, $w, $h) }
function New-AiTime([double]$ms) { [System.Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::FromMilliseconds([Math]::Max(0.0, $ms))) }
function Get-AiFps { [Math]::Min(30, [int]$cfg.animFps) }
function Set-AiAt($el, [double]$x, [double]$y) {
    [System.Windows.Controls.Canvas]::SetLeft($el, $x)
    [System.Windows.Controls.Canvas]::SetTop($el, $y)
}

# keys = list of @(time in ms, value), times in rising order; 'smooth' eases between them, otherwise linear
function Start-AiKeys($target, $property, $keys, [switch]$smooth, [switch]$step) {
    $a = New-Object System.Windows.Media.Animation.DoubleAnimationUsingKeyFrames
    foreach ($k in $keys) {
        $time = New-AiTime $k[0]
        if ($step) { $frame = New-Object System.Windows.Media.Animation.DiscreteDoubleKeyFrame([double]$k[1], $time) }
        elseif ($smooth) {
            $frame = New-Object System.Windows.Media.Animation.EasingDoubleKeyFrame([double]$k[1], $time)
            $frame.EasingFunction = New-Object System.Windows.Media.Animation.CubicEase -Property @{ EasingMode = 'EaseInOut' }
        } else { $frame = New-Object System.Windows.Media.Animation.LinearDoubleKeyFrame([double]$k[1], $time) }
        [void]$a.KeyFrames.Add($frame)
    }
    [System.Windows.Media.Animation.Timeline]::SetDesiredFrameRate($a, (Get-AiFps))
    $target.BeginAnimation($property, $a)
}

# hidden until $on, visible until $off (0 = stays)
function Show-AiAt($el, [double]$on, [double]$off = 0, [double]$alpha = 1) {
    $el.Opacity = 0
    $keys = New-Object System.Collections.ArrayList
    [void]$keys.Add(@(0, 0))
    [void]$keys.Add(@($on, 0))
    [void]$keys.Add(@(($on + 90), $alpha))
    if ($off -gt $on) {
        [void]$keys.Add(@([Math]::Max($off, $on + 100), $alpha))
        [void]$keys.Add(@(([Math]::Max($off, $on + 100) + 150), 0))
    }
    Start-AiKeys $el ([System.Windows.UIElement]::OpacityProperty) $keys
}

function Add-AiPath($board, $geometry, [string]$fill, [string]$stroke, [double]$thick = 1) {
    $p = New-Object System.Windows.Shapes.Path
    $p.Data = $geometry
    if ($fill) { $p.Fill = New-AiBrush $fill }
    if ($stroke) { $p.Stroke = New-AiBrush $stroke; $p.StrokeThickness = $thick; $p.StrokeLineJoin = 'Round' }
    [void]$board.Children.Add($p)
    $p
}
function Add-AiShape($board, [string]$data, [string]$fill, [string]$stroke, [double]$thick = 1) {
    Add-AiPath $board ([System.Windows.Media.Geometry]::Parse($data)) $fill $stroke $thick
}
function Add-AiBox($board, [double]$x, [double]$y, [double]$w, [double]$h, [string]$fill, [string]$stroke = '', [double]$thick = 1) {
    $g = New-Object System.Windows.Media.RectangleGeometry((New-AiRect $x $y $w $h))
    Add-AiPath $board $g $fill $stroke $thick
}
function Add-AiLabel($board, [string]$text, [double]$x, [double]$y, [double]$size, [string]$color, [string]$back = '') {
    $tb = New-Object System.Windows.Controls.TextBlock
    $tb.FontFamily = New-Object System.Windows.Media.FontFamily('Segoe UI')
    $tb.FontSize = $size; $tb.Text = $text
    $tb.Foreground = New-AiBrush $color
    if ($back) { $tb.Background = New-AiBrush $back; $tb.Padding = New-Object System.Windows.Thickness(3, 1, 3, 1) }
    Set-AiAt $tb $x $y
    [void]$board.Children.Add($tb)
    $tb
}

# the bounding box of a selection: thin blue frame with 8 small handles
function Add-AiSelection($board, [double]$x, [double]$y, [double]$w, [double]$h) {
    $box = New-Object System.Windows.Controls.Canvas
    [void](Add-AiBox $box $x $y $w $h '' $script:aiBlue 1.2)
    $data = New-Object System.Text.StringBuilder
    foreach ($fx in 0, 0.5, 1) {
        foreach ($fy in 0, 0.5, 1) {
            if ($fx -eq 0.5 -and $fy -eq 0.5) { continue }
            [void]$data.AppendFormat($script:aiInv, 'M{0:0.#},{1:0.#} h6 v6 h-6 Z ', ($x + $w * $fx - 3), ($y + $h * $fy - 3))
        }
    }
    [void](Add-AiShape $box $data.ToString() '#FFFFFFFF' $script:aiBlue 1)
    [void]$board.Children.Add($box)
    $box
}

# mouse pointers, hot spot at 0,0: black = selection, white = direct selection, pen, text
function New-AiCursor($board, [string]$kind) {
    $c = New-Object System.Windows.Controls.Canvas
    if ($kind -eq 'pen') {
        [void](Add-AiShape $c 'M0,0 L3,11 L9,19 L17,13 L11,5 Z' '#FFFFFFFF' '#FF111111' 1.2)
        [void](Add-AiShape $c 'M0,0 L7,9' '' '#FF111111' 1)
        [void](Add-AiShape $c 'M10,21 L19,14 L22,18 L13,25 Z' '#FF111111' '#FFFFFFFF' 0.8)
    } elseif ($kind -eq 'text') {
        [void](Add-AiShape $c 'M-4,-9 L4,-9 M0,-9 L0,9 M-4,9 L4,9' '' '#FF111111' 3)
        [void](Add-AiShape $c 'M-4,-9 L4,-9 M0,-9 L0,9 M-4,9 L4,9' '' '#FFFFFFFF' 1.2)
    } else {
        $fill = '#FF111111'; $edge = '#FFFFFFFF'
        if ($kind -eq 'direct') { $fill = '#FFFFFFFF'; $edge = '#FF111111' }
        [void](Add-AiShape $c 'M0,0 L0,17 L4.5,13 L7.5,20 L10.5,18.7 L7.5,12 L13,12 Z' $fill $edge 1.2)
    }
    [System.Windows.Controls.Panel]::SetZIndex($c, 50)
    [void]$board.Children.Add($c)
    $c
}
# path = list of @(time, x, y)
function Move-AiCursor($cursor, $path, [switch]$linear) {
    $xs = New-Object System.Collections.ArrayList; $ys = New-Object System.Collections.ArrayList
    foreach ($p in $path) { [void]$xs.Add(@($p[0], $p[1])); [void]$ys.Add(@($p[0], $p[2])) }
    Set-AiAt $cursor $path[0][1] $path[0][2]
    Start-AiKeys $cursor ([System.Windows.Controls.Canvas]::LeftProperty) $xs -smooth:(-not $linear)
    Start-AiKeys $cursor ([System.Windows.Controls.Canvas]::TopProperty) $ys -smooth:(-not $linear)
}

function Get-AiFontKey { '{0}|{1}|{2}' -f $main.FontFamily.Source, $main.FontWeight, $main.FontStyle }
function New-AiFormatted([string]$text, $face, [double]$size) {
    New-Object System.Windows.Media.FormattedText($text, [System.Globalization.CultureInfo]::CurrentUICulture,
        [System.Windows.FlowDirection]::LeftToRight, $face, $size, [System.Windows.Media.Brushes]::White)
}

# wrap the line into the area and give the place of every word
function Get-AiLayout([string]$text, $area) {
    $words = @($text -split '\s+' | Where-Object { $_ })
    $face = New-Object System.Windows.Media.Typeface($main.FontFamily, $main.FontStyle, $main.FontWeight, [System.Windows.FontStretches]::Normal)
    $key = Get-AiFontKey
    if ($script:aiWidths.Count -gt 600) { $script:aiWidths = @{} }
    $widths = @(foreach ($w in $words) {
        $k = "$key|$w"
        if (-not $script:aiWidths.ContainsKey($k)) { $script:aiWidths[$k] = [double](New-AiFormatted $w $face 100).Width }
        $script:aiWidths[$k]
    })
    $widest = 0.0
    foreach ($w in $widths) { $widest = [Math]::Max($widest, $w) }
    $maxW = [double]$area.w * 0.84; $maxH = [double]$area.h * 0.62
    $font = 46.0
    while ($true) {
        $space = $font * 0.28
        $rows = New-Object System.Collections.ArrayList
        $row = New-Object System.Collections.ArrayList
        $used = 0.0
        for ($i = 0; $i -lt $words.Count; $i++) {
            $ww = $widths[$i] * $font / 100
            if ($row.Count -gt 0 -and $used + $space + $ww -gt $maxW) {
                [void]$rows.Add(@{ items = $row; width = $used })
                $row = New-Object System.Collections.ArrayList
                $used = 0.0
            }
            if ($row.Count -gt 0) { $used += $space }
            [void]$row.Add(@{ text = $words[$i]; w = $ww; offset = $used })
            $used += $ww
        }
        [void]$rows.Add(@{ items = $row; width = $used })
        $rowH = $font * 1.3
        if (($rows.Count * $rowH -le $maxH -and $widest * $font / 100 -le $maxW) -or $font -le 11) { break }
        $font -= 2
    }
    $top = [double]$area.y + ([double]$area.h - $rows.Count * $rowH) / 2
    $list = New-Object System.Collections.ArrayList
    $full = 0.0; $r = 0
    foreach ($line in $rows) {
        $left = [double]$area.x + ([double]$area.w - $line.width) / 2
        $full = [Math]::Max($full, $line.width)
        foreach ($item in $line.items) {
            [void]$list.Add(@{ text = $item.text; x = $left + $item.offset; y = $top + $r * $rowH; w = $item.w; h = $font * 1.25 })
        }
        $r++
    }
    @{ words = $list; font = $font; face = $face; x = $area.x + ($area.w - $full) / 2 - 7; y = $top - 4; w = $full + 14; h = $rows.Count * $rowH + 4 }
}

# outline of one word at 0,0 (built once, then reused)
function Get-AiShape([string]$text, $face, [double]$font) {
    $key = '{0}|{1}|{2}' -f (Get-AiFontKey), $font, $text
    $shape = $script:aiShapes[$key]
    if ($null -eq $shape) {
        if ($script:aiShapes.Count -gt 250) { $script:aiShapes = @{} }
        $geometry = (New-AiFormatted $text $face $font).BuildGeometry((New-AiPoint 0 0))
        if ($null -ne $geometry) { $geometry.Freeze() }
        $shape = @{ geometry = $geometry; marks = $null }
        $script:aiShapes[$key] = $shape
    }
    $shape
}

# one word = one holder with one filled path; without a window a dark edge keeps it readable over a game
function Add-AiWord($board, $layout, $word, $brush, [bool]$edge) {
    $shape = Get-AiShape $word.text $layout.face $layout.font
    $holder = New-Object System.Windows.Controls.Canvas
    Set-AiAt $holder $word.x $word.y
    $path = $null
    if ($null -ne $shape.geometry) {
        if ($edge) { [void](Add-AiPath $holder $shape.geometry '' '#D0000000' 3.5) }
        $path = Add-AiPath $holder $shape.geometry '' ''
        $path.Fill = $brush
    }
    [void]$board.Children.Add($holder)
    @{ holder = $holder; path = $path; shape = $shape }
}

# anchor points and direction handles of an outline, as three path strings (at most about 70 points per word)
function Get-AiMarks($shape) {
    if ($null -ne $shape.marks) { return $shape.marks }
    $anchors = New-Object System.Collections.ArrayList
    $handles = New-Object System.Collections.ArrayList
    if ($null -ne $shape.geometry) {
        foreach ($figure in [System.Windows.Media.PathGeometry]::CreateFromGeometry($shape.geometry).Figures) {
            $from = $figure.StartPoint
            [void]$anchors.Add($from)
            foreach ($s in $figure.Segments) {
                if ($s -is [System.Windows.Media.BezierSegment]) {
                    [void]$handles.Add(@($s.Point3, $s.Point2))
                    $from = $s.Point3; [void]$anchors.Add($from)
                } elseif ($s -is [System.Windows.Media.PolyBezierSegment]) {
                    for ($i = 2; $i -lt $s.Points.Count; $i += 3) {
                        [void]$handles.Add(@($s.Points[$i], $s.Points[$i - 1]))
                        $from = $s.Points[$i]; [void]$anchors.Add($from)
                    }
                } elseif ($s -is [System.Windows.Media.LineSegment]) { $from = $s.Point; [void]$anchors.Add($from) }
                elseif ($s -is [System.Windows.Media.PolyLineSegment]) { foreach ($p in $s.Points) { [void]$anchors.Add($p) } }
                elseif ($s -is [System.Windows.Media.QuadraticBezierSegment]) { $from = $s.Point2; [void]$anchors.Add($from) }
                elseif ($s -is [System.Windows.Media.PolyQuadraticBezierSegment]) {
                    for ($i = 1; $i -lt $s.Points.Count; $i += 2) { [void]$anchors.Add($s.Points[$i]) }
                }
            }
        }
    }
    $squares = New-Object System.Text.StringBuilder
    $lines = New-Object System.Text.StringBuilder
    $step = [Math]::Max(1, [int][Math]::Ceiling($anchors.Count / 70))
    for ($i = 0; $i -lt $anchors.Count; $i += $step) {
        [void]$squares.AppendFormat($script:aiInv, 'M{0:0.#},{1:0.#} h3 v3 h-3 Z ', ($anchors[$i].X - 1.5), ($anchors[$i].Y - 1.5))
    }
    $step = [Math]::Max(1, [int][Math]::Ceiling($handles.Count / 20))
    for ($i = 0; $i -lt $handles.Count; $i += $step) {
        $h = $handles[$i]
        [void]$lines.AppendFormat($script:aiInv, 'M{0:0.#},{1:0.#} L{2:0.#},{3:0.#} ', $h[0].X, $h[0].Y, $h[1].X, $h[1].Y)
    }
    $shape.marks = @{ squares = $squares.ToString(); lines = $lines.ToString(); points = $anchors }
    $shape.marks
}
function Add-AiAnchors($holder, $shape) {
    $marks = Get-AiMarks $shape
    $layer = New-Object System.Windows.Controls.Canvas
    if ($marks.lines) { [void](Add-AiShape $layer $marks.lines '' $script:aiBlue 0.6) }
    if ($marks.squares) { [void](Add-AiShape $layer $marks.squares '#FFFFFFFF' $script:aiBlue 0.7) }
    [void]$holder.Children.Add($layer)
    $layer
}

# ---------- pen tool: the outline appears behind the pen, then the word is filled ----------
function Add-AiPen($board, $layout, [string]$ink, [bool]$edge, [double]$dur) {
    $count = $layout.words.Count
    $slot = $dur * 0.84 / $count
    $brush = New-AiBrush $ink
    $path = New-Object System.Collections.ArrayList
    for ($n = 0; $n -lt $count; $n++) {
        $w = $layout.words[$n]
        $start = $slot * $n; $end = $start + $slot
        # the word is readable (faint) from the first moment
        $word = Add-AiWord $board $layout $w $brush $edge
        Start-AiKeys $word.holder ([System.Windows.UIElement]::OpacityProperty) @(@(0, 0.35), @($end, 0.35), @(($end + 120), 1))
        if ($null -eq $word.path) { continue }

        $line = New-Object System.Windows.Controls.Canvas
        Set-AiAt $line $w.x $w.y
        [void](Add-AiPath $line $word.shape.geometry '' $script:aiBlue 1.2)
        $empty = New-AiRect -3 -6 0.1 ($w.h + 12)
        $clip = New-Object System.Windows.Media.RectangleGeometry($empty)
        $line.Clip = $clip
        $wipe = New-Object System.Windows.Media.Animation.RectAnimation($empty, (New-AiRect -3 -6 ($w.w + 6) ($w.h + 12)),
            (New-Object System.Windows.Duration([TimeSpan]::FromMilliseconds($slot))))
        $wipe.BeginTime = [TimeSpan]::FromMilliseconds($start)
        [System.Windows.Media.Animation.Timeline]::SetDesiredFrameRate($wipe, (Get-AiFps))
        $clip.BeginAnimation([System.Windows.Media.RectangleGeometry]::RectProperty, $wipe)
        [void]$board.Children.Add($line)
        Show-AiAt $line 0 ($end + 120)

        $marks = Add-AiAnchors $word.holder $word.shape
        Show-AiAt $marks $start ($end + 200)

        # the pen hops along anchor points, from left to right
        $points = @((Get-AiMarks $word.shape).points)
        if ($points.Count -eq 0) { continue }
        for ($k = 0; $k -lt 8; $k++) {
            $pt = $points[[int][Math]::Floor($k * $points.Count / 8)]
            [void]$path.Add(@(($start + $slot * $k / 8), ($w.x + $w.w * $k / 8), ($w.y + $pt.Y)))
        }
    }
    if ($path.Count -gt 0) {
        $pen = New-AiCursor $board 'pen'
        Move-AiCursor $pen $path -linear
        Show-AiAt $pen 0 ($dur * 0.86)
    }
    Show-AiAt (Add-AiSelection $board $layout.x $layout.y $layout.w $layout.h) ($dur * 0.88)
}

# ---------- selection tool: the words lie a little off and are dragged into place, with smart guides ----------
function Add-AiDrag($board, $layout, [string]$ink, [bool]$edge, [double]$dur, $area) {
    $cursor = New-AiCursor $board 'select'
    $count = $layout.words.Count
    $slot = $dur * 0.86 / $count
    $brush = New-AiBrush $ink
    $path = New-Object System.Collections.ArrayList
    # one selection frame and one guide are reused for every word
    $guide = Add-AiShape $board ('M{0},0 L{1},0' -f [int]($area.x + 6), [int]($area.x + $area.w - 6)) '' $script:aiMagenta 0.9
    $guideY = New-Object System.Collections.ArrayList
    for ($i = 0; $i -lt $count; $i++) {
        $w = $layout.words[$i]
        $dx = [double]($rand.Next(-30, 31))
        $dy = [double]($rand.Next(18, 34)); if ($i % 2) { $dy = -$dy }
        $grab = $slot * $i + $slot * 0.25
        $drop = $slot * ($i + 1)

        $word = Add-AiWord $board $layout $w $brush $edge
        $shift = New-Object System.Windows.Media.TranslateTransform($dx, $dy)
        $word.holder.RenderTransform = $shift
        Start-AiKeys $shift ([System.Windows.Media.TranslateTransform]::XProperty) @(@(0, $dx), @($grab, $dx), @($drop, 0)) -smooth
        Start-AiKeys $shift ([System.Windows.Media.TranslateTransform]::YProperty) @(@(0, $dy), @($grab, $dy), @($drop, 0)) -smooth
        Start-AiKeys $word.holder ([System.Windows.UIElement]::OpacityProperty) @(@(0, 0.7), @($grab, 0.7), @(($grab + 100), 1))

        $hx = $w.x + $w.w * 0.6; $hy = $w.y + $w.h * 0.55
        [void]$path.Add(@($grab, ($hx + $dx), ($hy + $dy)))
        [void]$path.Add(@($drop, $hx, $hy))
        [void]$guideY.Add(@(($grab - 1), ($w.y + $w.h * 0.8)))
    }
    Start-AiKeys $guide ([System.Windows.Controls.Canvas]::TopProperty) $guideY -step
    Show-AiAt $guide ($slot * 0.6) ($dur * 0.88)
    [void]$path.Add(@(($dur * 0.96), ($layout.x + $layout.w + 14), ($layout.y + $layout.h + 10)))
    Move-AiCursor $cursor $path
    Show-AiAt (Add-AiSelection $board $layout.x $layout.y $layout.w $layout.h) ($dur * 0.88)
}

# ---------- scale and rotate: a corner handle is dragged out, then the object is turned ----------
function Add-AiScale($board, $layout, [string]$ink, [bool]$edge, [double]$dur) {
    $cx = $layout.x + $layout.w / 2; $cy = $layout.y + $layout.h / 2
    $item = New-Object System.Windows.Controls.Canvas
    $brush = New-AiBrush $ink
    foreach ($w in $layout.words) { [void](Add-AiWord $item $layout $w $brush $edge) }
    [void](Add-AiSelection $item $layout.x $layout.y $layout.w $layout.h)
    $scale = New-Object System.Windows.Media.ScaleTransform(0.7, 0.7, $cx, $cy)
    $turn = New-Object System.Windows.Media.RotateTransform(0, $cx, $cy)
    $chain = New-Object System.Windows.Media.TransformGroup
    [void]$chain.Children.Add($scale); [void]$chain.Children.Add($turn)
    $item.RenderTransform = $chain
    [void]$board.Children.Add($item)

    # time, size, angle
    $steps = @( @(0, 0.7, 0), @(0.3, 1.1, 0), @(0.42, 1.0, 0), @(0.52, 1.0, 0), @(0.68, 1.0, -12), @(0.82, 1.0, 5), @(0.92, 1.0, 0) )
    $sizes = New-Object System.Collections.ArrayList; $angles = New-Object System.Collections.ArrayList
    $path = New-Object System.Collections.ArrayList
    foreach ($s in $steps) {
        $time = $dur * $s[0]
        [void]$sizes.Add(@($time, $s[1])); [void]$angles.Add(@($time, $s[2]))
        # the pointer stays on the bottom right corner (a little outside it while rotating)
        $reach = 0; if ($s[0] -ge 0.5 -and $s[0] -lt 0.9) { $reach = 9 }
        $px = $layout.w / 2 * $s[1] + $reach; $py = $layout.h / 2 * $s[1] + $reach
        $rad = $s[2] * [Math]::PI / 180
        [void]$path.Add(@($time, ($cx + $px * [Math]::Cos($rad) - $py * [Math]::Sin($rad)), ($cy + $px * [Math]::Sin($rad) + $py * [Math]::Cos($rad))))
    }
    foreach ($p in ([System.Windows.Media.ScaleTransform]::ScaleXProperty), ([System.Windows.Media.ScaleTransform]::ScaleYProperty)) { Start-AiKeys $scale $p $sizes -smooth }
    Start-AiKeys $turn ([System.Windows.Media.RotateTransform]::AngleProperty) $angles -smooth
    $cursor = New-AiCursor $board 'select'
    Move-AiCursor $cursor $path

    $low = $layout.y + $layout.h + 8
    $label = Add-AiLabel $board ('W: {0:N0} px  H: {1:N0} px' -f $layout.w, $layout.h) ($cx - 45) $low 9 '#FFFFFFFF' $script:aiBlue
    Show-AiAt $label ($dur * 0.05) ($dur * 0.45)
    $label = Add-AiLabel $board ('Rotate: -12{0}' -f [char]0x00B0) ($cx - 28) ($low + 10) 9 '#FFFFFFFF' $script:aiBlue
    Show-AiAt $label ($dur * 0.56) ($dur * 0.86)
}

# ---------- swatches: the line is selected and colours are tried on it ----------
function Add-AiColor($board, $layout, [string]$ink, [bool]$edge, [double]$dur, $area) {
    $colors = '#FFFF4D6D', '#FFFFC93C', '#FF22C55E', '#FF38BDF8', '#FFA855F7', '#FFFF7A1A'
    # not from the cache: this brush is animated
    $brush = New-Object System.Windows.Media.SolidColorBrush(ConvertTo-Color $ink)
    foreach ($w in $layout.words) { [void](Add-AiWord $board $layout $w $brush $edge) }
    Show-AiAt (Add-AiSelection $board $layout.x $layout.y $layout.w $layout.h) ($dur * 0.05)

    $px = $area.x + ($area.w - $colors.Count * 20 - 8) / 2
    $py = [Math]::Min($area.y + $area.h - 36, $layout.y + $layout.h + 16)
    $panel = New-Object System.Windows.Controls.Canvas
    [void](Add-AiBox $panel $px $py ($colors.Count * 20 + 8) 34 '#F2333333' '#FF5A5A5A' 1)
    [void](Add-AiLabel $panel 'Swatches' ($px + 5) ($py + 1) 8 '#FFDDDDDD')
    for ($i = 0; $i -lt $colors.Count; $i++) { [void](Add-AiBox $panel ($px + 6 + $i * 20) ($py + 14) 16 16 $colors[$i] '#FF111111' 1) }
    [void]$board.Children.Add($panel)
    Show-AiAt $panel ($dur * 0.06)

    $picks = @(0..($colors.Count - 1) | Sort-Object { $rand.Next() } | Select-Object -First 3)
    $cursor = New-AiCursor $board 'select'
    $path = New-Object System.Collections.ArrayList
    [void]$path.Add(@(0, ($layout.x + $layout.w / 2), ($layout.y + $layout.h / 2)))
    $anim = New-Object System.Windows.Media.Animation.ColorAnimationUsingKeyFrames
    [void]$anim.KeyFrames.Add((New-Object System.Windows.Media.Animation.DiscreteColorKeyFrame((ConvertTo-Color $ink), (New-AiTime 0))))
    $times = 0.25, 0.52, 0.8
    $mark = Add-AiBox $board 0 ($py + 12) 20 20 '' '#FFFFFFFF' 1.5
    $markX = New-Object System.Collections.ArrayList
    for ($i = 0; $i -lt 3; $i++) {
        $k = $picks[$i]
        $sx = $px + 14 + $k * 20; $sy = $py + 22
        $time = $dur * $times[$i]
        [void]$path.Add(@(($time - 30), $sx, $sy))
        [void]$path.Add(@(($time + $dur * 0.07), $sx, $sy))
        [void]$anim.KeyFrames.Add((New-Object System.Windows.Media.Animation.DiscreteColorKeyFrame((ConvertTo-Color $colors[$k]), (New-AiTime $time))))
        [void]$markX.Add(@($time, ($px + 4 + $k * 20)))
    }
    Start-AiKeys $mark ([System.Windows.Controls.Canvas]::LeftProperty) $markX -step
    Show-AiAt $mark ($dur * $times[0])
    $brush.BeginAnimation([System.Windows.Media.SolidColorBrush]::ColorProperty, $anim)
    Move-AiCursor $cursor $path
}

# ---------- type tool, Create Outlines, direct selection pulls one word, then undo ----------
function Add-AiOutline($board, $layout, [string]$ink, [bool]$edge, [double]$dur, $area) {
    $brush = New-AiBrush $ink
    $count = $layout.words.Count
    $slot = $dur * 0.26 / $count
    $words = New-Object System.Collections.ArrayList
    $caret = New-AiCursor $board 'text'
    $path = New-Object System.Collections.ArrayList
    for ($n = 0; $n -lt $count; $n++) {
        $w = $layout.words[$n]
        $word = Add-AiWord $board $layout $w $brush $edge
        [void]$words.Add($word)
        Start-AiKeys $word.holder ([System.Windows.UIElement]::OpacityProperty) @(@(0, 0), @(($slot * $n), 1)) -step
        [void]$path.Add(@(($slot * $n), ($w.x + $w.w), ($w.y + $layout.font * 0.65)))
    }
    Move-AiCursor $caret $path -linear
    Show-AiAt $caret 0 ($dur * 0.32)

    # context menu entry that is clicked
    $mx = $layout.x + $layout.w * 0.55
    $my = [Math]::Min($area.y + $area.h - 24, $layout.y + $layout.h + 8)
    $menu = Add-AiLabel $board 'Create Outlines   Shift+Ctrl+O' $mx $my 9 '#FFFFFFFF' '#F2333333'
    Show-AiAt $menu ($dur * 0.3) ($dur * 0.46)

    $n = $rand.Next($count)
    $pick = $words[$n]; $w = $layout.words[$n]
    $ax = $w.x + $w.w / 2; $ay = $w.y + $layout.font * 0.6
    $cursor = New-AiCursor $board 'direct'
    Move-AiCursor $cursor @(
        @(0, ($area.x + $area.w * 0.9), ($area.y + $area.h * 0.9)),
        @(($dur * 0.32), ($mx + 60), ($my + 30)),
        @(($dur * 0.43), ($mx + 30), ($my + 7)),
        @(($dur * 0.58), $ax, $ay),
        @(($dur * 0.72), ($ax + 14), ($ay - 24)),
        @(($dur * 0.82), ($ax + 14), ($ay - 24)),
        @(($dur * 0.96), ($layout.x + $layout.w + 12), ($layout.y + $layout.h + 8)))
    Show-AiAt $cursor ($dur * 0.32)

    foreach ($item in $words) { Show-AiAt (Add-AiAnchors $item.holder $item.shape) ($dur * 0.45) ($dur * 0.9) }
    $shift = New-Object System.Windows.Media.TranslateTransform
    $pick.holder.RenderTransform = $shift
    Start-AiKeys $shift ([System.Windows.Media.TranslateTransform]::XProperty) @(@(0, 0), @(($dur * 0.58), 0), @(($dur * 0.72), 14), @(($dur * 0.84), 14), @(($dur * 0.88), 0)) -smooth
    Start-AiKeys $shift ([System.Windows.Media.TranslateTransform]::YProperty) @(@(0, 0), @(($dur * 0.58), 0), @(($dur * 0.72), -24), @(($dur * 0.84), -24), @(($dur * 0.88), 0)) -smooth
    $undo = Add-AiLabel $board 'Ctrl + Z' ($ax - 20) $my 10 '#FFFFFFFF' '#F2333333'
    Show-AiAt $undo ($dur * 0.83) ($dur * 0.95)
}

# ---------- the editor window around the artboard ----------
function New-AiWindow([string]$kind) {
    $board = New-Object System.Windows.Controls.Canvas
    [void](Add-AiBox $board 0 0 520 340 '#FF323232' '#FF151515' 1)
    [void](Add-AiLabel $board 'File   Edit   Object   Type   Select   Effect   View   Window   Help' 8 3 9 '#FFD6D6D6')
    foreach ($i in 0..2) { [void](Add-AiBox $board (466 + $i * 17) 8 8 1.5 '#FFBBBBBB') }
    [void](Add-AiBox $board 0 20 520 20 '#FF3D3D3D')
    $info = Add-AiLabel $board '' 36 23 9 '#FFD6D6D6'

    $title = 'Untitled-1* @ 100% (RGB/Preview)'
    [void](Add-AiBox $board 32 40 190 16 '#FF4A4A4A')
    [void](Add-AiLabel $board $title 38 42 8.5 '#FFEEEEEE')
    [void](Add-AiBox $board 32 56 376 268 '#FF1F1F1F')
    [void](Add-AiBox $board 46 68 348 244 '#FFFFFFFF')

    # toolbar: selection, direct selection, pen, type, rectangle, eyedropper
    $icons = @(
        'M2,0 L2,13 L5.5,10 L7.5,15 L9.8,14 L7.8,9.3 L12,9.3 Z',
        'M2,0 L2,13 L5.5,10 L7.5,15 L9.8,14 L7.8,9.3 L12,9.3 Z',
        'M7,0 L12,9 L9,14 L5,14 L2,9 Z M7,0 L7,8',
        'M1,2 L13,2 M7,2 L7,14 M5,14 L9,14',
        'M1,2 L13,2 L13,13 L1,13 Z',
        'M9,1 L13,5 L5,13 L1,14 L2,10 Z')
    $active = @{ select = 0; scale = 0; color = 5; pen = 2; outline = 3 }[$kind]
    for ($i = 0; $i -lt $icons.Count; $i++) {
        $y = 46 + $i * 26
        if ($i -eq $active) { [void](Add-AiBox $board 4 ($y - 4) 24 23 '#FF1B1B1B') }
        $fill = ''; if ($i -eq 0) { $fill = '#FFE6E6E6' }
        $icon = Add-AiShape $board $icons[$i] $fill '#FFE6E6E6' 1.1
        Set-AiAt $icon 9 $y
    }
    [void](Add-AiBox $board 6 210 14 14 '#FFFFFFFF' '#FF111111' 1)
    [void](Add-AiBox $board 13 218 14 14 '' '#FFE6E6E6' 2)

    [void](Add-AiLabel $board 'Layers' 416 46 9.5 '#FFFFFFFF')
    $rows = @(for ($i = 0; $i -lt 7; $i++) {
        $row = New-Object System.Windows.Controls.Canvas
        $y = 64 + $i * 19
        [void](Add-AiBox $row 414 $y 102 17 '#FF454545')
        [void](Add-AiBox $row 418 ($y + 3) 2.5 11 $script:aiBlue)
        $label = Add-AiLabel $row '' 426 ($y + 2) 8.5 '#FFE0E0E0'
        [void]$board.Children.Add($row)
        @{ row = $row; label = $label }
    })
    [void](Add-AiLabel $board 'Swatches' 416 214 9.5 '#FFFFFFFF')
    $all = '#FFFFFFFF', '#FF000000', '#FFFF4D6D', '#FFFFC93C', '#FF22C55E', '#FF38BDF8', '#FF2F6BFF', '#FFA855F7', '#FFFF7A1A', '#FF8B5E3C', '#FF9CA3AF', '#FFFF8AD8'
    for ($i = 0; $i -lt $all.Count; $i++) { [void](Add-AiBox $board (416 + ($i % 6) * 16) (232 + [Math]::Floor($i / 6) * 16) 13 13 $all[$i] '#FF151515' 1) }
    [void](Add-AiLabel $board '100%   |   Artboard 1' 36 325 8.5 '#FFBBBBBB')
    @{ el = $board; info = $info; rows = $rows; parent = $null; scale = 0.0 }
}

# put the cached window on the new board and change only what differs per line
function Add-AiWindow($board, [string]$kind, [string]$text, [double]$font, [double]$scale) {
    $win = $script:aiChrome[$kind]
    if ($null -eq $win) { $win = New-AiWindow $kind; $script:aiChrome[$kind] = $win }
    if ($null -ne $win.parent) { [void]$win.parent.Children.Remove($win.el) }
    # drawn once into a bitmap, so it is not redrawn on every animation frame
    if ([Math]::Abs($scale - $win.scale) -gt 0.05) {
        $cache = New-Object System.Windows.Media.BitmapCache
        $cache.RenderAtScale = $scale; $cache.SnapsToDevicePixels = $true
        $win.el.CacheMode = $cache
        $win.scale = $scale
    }
    $family = ([string]$main.FontFamily.Source) -replace '^.*#', ''
    $win.info.Text = 'Character:  {0}     {1:N0} pt     Opacity: 100%' -f $family, $font
    $names = @($text -split '\s+' | Where-Object { $_ } | Select-Object -First 7)
    for ($i = 0; $i -lt 7; $i++) {
        $r = $win.rows[$i]
        if ($i -ge $names.Count) { $r.row.Visibility = 'Collapsed'; continue }
        $name = [string]$names[$i]
        if ($name.Length -gt 13) { $name = $name.Substring(0, 12) + '..' }
        $r.label.Text = $name
        $r.row.Visibility = 'Visible'
    }
    [void]$board.Children.Add($win.el)
    $win.parent = $board
}

function Build-Illustrator([string]$text, $spec) {
    $collage.Children.Clear()
    if (-not $text.Trim()) { return }
    $kind = [string]$spec['ai']
    if ($kind -eq 'mix') { $script:aiTurn = ($script:aiTurn + 1) % $script:aiKinds.Count; $kind = $script:aiKinds[$script:aiTurn] }
    $window_ = [bool]$spec['win']

    $areaW = [Math]::Max([double]100, $window.Width - 60)
    $areaH = [Math]::Max([double]80, $window.Height - 100)
    $collage.Width = $areaW; $collage.Height = $areaH

    $board = New-Object System.Windows.Controls.Canvas
    if ($window_) { $board.Width = 520; $board.Height = 340; $area = @{ x = 46.0; y = 68.0; w = 348.0; h = 244.0 } }
    else { $board.Width = 420; $board.Height = 220; $area = @{ x = 0.0; y = 0.0; w = 420.0; h = 220.0 } }
    $view = New-Object System.Windows.Controls.Viewbox
    $view.Width = $areaW; $view.Height = $areaH
    $view.Child = $board
    [void]$collage.Children.Add($view)

    $ink = '#FFFFFFFF'; $edge = $true
    if ($window_) { $ink = '#FF1A1A1A'; $edge = $false }
    elseif ($main.Foreground -is [System.Windows.Media.SolidColorBrush] -and $main.Foreground.Color.A -gt 0) { $ink = $main.Foreground.Color.ToString() }

    $layout = Get-AiLayout $text.Trim() $area
    if ($layout.words.Count -eq 0) { return }
    if ($window_) { Add-AiWindow $board $kind $text.Trim() $layout.font ([Math]::Max(0.5, [Math]::Min(3.0, [Math]::Min($areaW / 520, $areaH / 340)))) }

    # the edit is short, so the line is finished and readable well before it has been sung
    $speed = [Math]::Max(0.2, [double]$cfg.speed / 100)
    $dur = 1000 * [Math]::Max(0.8, [Math]::Min(2.2, [double]$script:lineSecs * 0.5)) / $speed

    if ($kind -eq 'pen') { Add-AiPen $board $layout $ink $edge $dur }
    elseif ($kind -eq 'select') { Add-AiDrag $board $layout $ink $edge $dur $area }
    elseif ($kind -eq 'scale') { Add-AiScale $board $layout $ink $edge $dur }
    elseif ($kind -eq 'color') { Add-AiColor $board $layout $ink $edge $dur $area }
    else { Add-AiOutline $board $layout $ink $edge $dur $area }
}
