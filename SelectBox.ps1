# Animation category "Kotak Pilih": a selection box around the phrase being sung, in several versions.
# Loaded by LyricOverlay.ps1 right after the jumping-letter layer (it uses the same hidden probe block).
# The version on screen is $script:selStyle (the 'box' key of the animation), empty for all other animations.

$selLayer = New-Object System.Windows.Controls.Canvas
$selLayer.HorizontalAlignment = 'Left'
$selLayer.VerticalAlignment = 'Top'
$selLayer.IsHitTestVisible = $false
$selLayer.RenderTransform = $jumpScaleT
[void]$textStack.Children.Add($selLayer)

$script:selStyle = ''

function Hide-SelBox {
    $selLayer.Children.Clear()
    $script:selText = $null
    $script:selKey = ''
    $script:selStart = -1
    $script:selEl = $null
    $script:selExtra = @()
    $script:selGroups = @()
    $script:selCount = 0
}
Hide-SelBox

function New-SelBrush([string]$hex) { New-Object System.Windows.Media.SolidColorBrush(ConvertTo-Color $hex) }

# phrases of at most $max words (about 16 letters), never across two lines, ending at punctuation
function Get-SelGroups([string]$text, [int]$max) {
    $groups = @(); $g = $null
    foreach ($m in [regex]::Matches($text, '\S+')) {
        $rect = Get-GlyphRect $m.Index
        if ($null -eq $rect) { return @() }
        $end = $m.Index + $m.Length
        if ($g -and $g.count -lt $max -and ($end - $g.start) -le 16 -and [Math]::Abs($rect[1] - $g.y) -lt 2 -and $text[$g.end - 1] -notmatch '[,.!?;:]') {
            $g.end = $end; $g.count++
        } else {
            if ($g) { $groups += $g }
            $g = @{ start = $m.Index; end = $end; count = 1; y = $rect[1] }
        }
    }
    if ($g) { $groups += $g }
    $groups
}

# x, y, width, height of the letters $start..($end - 1), all on one line
function Get-SelRect([int]$start, [int]$end) {
    $first = Get-GlyphRect $start
    $last = Get-GlyphRect ($end - 1)
    if ($null -eq $first -or $null -eq $last) { return $null }
    @([double]$first[0], [double]$first[1], ([double]$last[0] + [double]$last[2] - [double]$first[0]), [double]$first[3])
}

# a text block with the same font as the lyric, placed exactly over the letters
function Add-SelText([string]$text, [double]$x, [double]$y, [string]$color) {
    $tb = New-Object System.Windows.Controls.TextBlock
    foreach ($property in 'FontFamily', 'FontSize', 'FontStyle', 'FontWeight', 'LineHeight', 'LineStackingStrategy') { $tb.$property = $main.$property }
    $tb.Text = $text
    $tb.Foreground = New-SelBrush $color
    [System.Windows.Controls.Canvas]::SetLeft($tb, $x)
    [System.Windows.Controls.Canvas]::SetTop($tb, $y)
    [void]$selLayer.Children.Add($tb)
    $tb
}

function Add-SelPlate([double]$x, [double]$y, [double]$w, [double]$h, [string]$color) {
    $plate = New-Object System.Windows.Shapes.Rectangle
    $plate.Width = $w; $plate.Height = $h
    $plate.Fill = New-SelBrush $color
    [System.Windows.Controls.Canvas]::SetLeft($plate, $x)
    [System.Windows.Controls.Canvas]::SetTop($plate, $y)
    [void]$selLayer.Children.Add($plate)
    $plate
}

# "Kertas": every line gets a light strip with dark letters, like the reference picture
function Add-SelPaper([string]$text) {
    $lines = @(); $line = $null
    foreach ($m in [regex]::Matches($text, '\S+')) {
        $rect = Get-GlyphRect $m.Index
        if ($null -eq $rect) { continue }
        if ($line -and [Math]::Abs($rect[1] - $line.y) -lt 2) { $line.end = $m.Index + $m.Length }
        else {
            if ($line) { $lines += $line }
            $line = @{ start = $m.Index; end = $m.Index + $m.Length; y = $rect[1] }
        }
    }
    if ($line) { $lines += $line }
    $pad = [double]$main.FontSize * 0.45
    foreach ($l in $lines) {
        $r = Get-SelRect $l.start $l.end
        if ($null -eq $r) { continue }
        [void](Add-SelPlate ($r[0] - $pad) $r[1] ($r[2] + 2 * $pad) $r[3] '#FFEDEDED')
        [void](Add-SelText $text.Substring($l.start, $l.end - $l.start) $r[0] $r[1] '#FF151515')
    }
}

# the box itself with its corner handles
function New-SelFrame($ink, [string]$style) {
    $size = [double]$main.FontSize
    $line = [Math]::Max(2.0, $size * 0.07)
    $d = [Math]::Max(7.0, $size * 0.26)
    $grid = New-Object System.Windows.Controls.Grid
    if ($style -eq 'dash') {
        $shape = New-Object System.Windows.Shapes.Rectangle
        $shape.Stroke = $ink; $shape.StrokeThickness = $line
        $dashes = New-Object System.Windows.Media.DoubleCollection
        $dashes.Add(3); $dashes.Add(2)
        $shape.StrokeDashArray = $dashes
        $run = New-Object System.Windows.Media.Animation.DoubleAnimation(0, -5, (New-Object System.Windows.Duration([TimeSpan]::FromMilliseconds(500))))
        $run.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
        $shape.BeginAnimation([System.Windows.Shapes.Shape]::StrokeDashOffsetProperty, $run)
    } else {
        $shape = New-Object System.Windows.Controls.Border
        $shape.BorderBrush = $ink
        $shape.BorderThickness = New-Object System.Windows.Thickness($line)
        if ($style -ne 'figma') { $shape.CornerRadius = New-Object System.Windows.CornerRadius($size * 0.1) }
    }
    [void]$grid.Children.Add($shape)
    $corners = if ($style -eq 'figma') { @(@('Left', 'Top'), @('Right', 'Top'), @('Left', 'Bottom'), @('Right', 'Bottom')) } else { @(@('Right', 'Top'), @('Left', 'Bottom')) }
    $o = -($d - $line) / 2
    foreach ($c in $corners) {
        if ($style -eq 'figma') {
            $dot = New-Object System.Windows.Shapes.Rectangle
            $dot.Fill = New-SelBrush '#FFFFFFFF'; $dot.Stroke = $ink; $dot.StrokeThickness = [Math]::Max(1.5, $line * 0.6)
        } else {
            $dot = New-Object System.Windows.Shapes.Ellipse
            $dot.Fill = $ink
        }
        $dot.Width = $d; $dot.Height = $d
        $dot.HorizontalAlignment = $c[0]; $dot.VerticalAlignment = $c[1]
        $left = 0; $top = 0; $right = 0; $bottom = 0
        if ($c[0] -eq 'Left') { $left = $o } else { $right = $o }
        if ($c[1] -eq 'Top') { $top = $o } else { $bottom = $o }
        $dot.Margin = New-Object System.Windows.Thickness($left, $top, $right, $bottom)
        [void]$grid.Children.Add($dot)
    }
    $grid
}

# animate the box from one rectangle (x, y, width, height) to another
function Move-SelFrame($el, $from, $to, [int]$ms, $ease) {
    $el.BeginAnimation([System.Windows.Controls.Canvas]::LeftProperty, (New-Anim $from[0] $to[0] $ms $ease))
    $el.BeginAnimation([System.Windows.Controls.Canvas]::TopProperty, (New-Anim $from[1] $to[1] $ms $ease))
    $el.BeginAnimation([System.Windows.FrameworkElement]::WidthProperty, (New-Anim $from[2] $to[2] $ms $ease))
    $el.BeginAnimation([System.Windows.FrameworkElement]::HeightProperty, (New-Anim $from[3] $to[3] $ms $ease))
}

# mouse pointer and size label of the "Kursor" and "Figma" versions
function Add-SelPointer($from, $to, [int]$ms, $ease) {
    $size = [double]$main.FontSize
    $arrow = New-Object System.Windows.Shapes.Path
    $arrow.Data = [System.Windows.Media.Geometry]::Parse('M0,0 L0,17 L4.5,13 L7.5,20 L10.5,18.7 L7.5,12 L13,12 Z')
    $arrow.Fill = New-SelBrush '#FF111111'; $arrow.Stroke = New-SelBrush '#FFFFFFFF'; $arrow.StrokeThickness = 1.2
    $k = [Math]::Max(0.8, $size / 34)
    $arrow.RenderTransform = New-Object System.Windows.Media.ScaleTransform($k, $k)
    [void]$selLayer.Children.Add($arrow)
    $arrow.BeginAnimation([System.Windows.Controls.Canvas]::LeftProperty, (New-Anim ($from[0] + $from[2]) ($to[0] + $to[2]) $ms $ease))
    $arrow.BeginAnimation([System.Windows.Controls.Canvas]::TopProperty, (New-Anim $from[1] $to[1] $ms $ease))
    $arrow
}

function Add-SelSize($rect) {
    $label = New-Object System.Windows.Controls.TextBlock
    $label.Text = ' {0:N0} {1} {2:N0} ' -f $rect[2], [char]0x00D7, $rect[3]
    $label.FontSize = [Math]::Max(10, [double]$main.FontSize * 0.28)
    $label.Foreground = New-SelBrush '#FFFFFFFF'
    $label.Background = New-SelBrush '#FF18A0FB'
    [System.Windows.Controls.Canvas]::SetLeft($label, $rect[0] + $rect[2] * 0.3)
    [System.Windows.Controls.Canvas]::SetTop($label, $rect[1] + $rect[3] + 4)
    [void]$selLayer.Children.Add($label)
    $label
}

# $index = the letter being sung
function Update-SelBox([int]$index) {
    $style = [string]$script:selStyle
    $text = [string]$script:target
    if (-not $style -or $script:isCollage -or $text.Length -eq 0 -or $text.Length -ne $script:display.Length) { return }
    if ($script:selText -cne $text) {
        Hide-SelBox
        if ($probeRun.Text -cne $text) { $probeRun.Text = $text; $script:rectCache = @{}; $script:probeDirty = $true }
        $max = if ($style -eq 'word') { 1 } else { 3 }
        $script:selGroups = @(Get-SelGroups $text $max)
        if ($script:selGroups.Count -eq 0) { return }
        if ($style -eq 'paper') { Add-SelPaper $text }
        $script:selText = $text
    }
    $index = [Math]::Max(0, [Math]::Min($text.Length - 1, $index))
    $group = $script:selGroups[0]
    foreach ($g in $script:selGroups) { if ($g.start -le $index) { $group = $g } }
    if ($group.start -eq $script:selStart) { return }
    $r = Get-SelRect $group.start $group.end
    if ($null -eq $r) { return }
    $script:selStart = $group.start
    $script:selCount++

    $size = [double]$main.FontSize
    $pad = $size * 0.14
    $to = @(($r[0] - $pad), $r[1], ($r[2] + 2 * $pad), $r[3])
    $d = [Math]::Max(7.0, $size * 0.26)
    # dragged out from the bottom-left corner towards the top right
    $from = @($to[0], ($to[1] + $to[3] - $d), $d, $d)
    $ms = 320
    $ease = $script:easeSet['cubicOut']

    $ink = switch ($style) {
        'paper' { New-SelBrush '#FF000000' }
        'figma' { New-SelBrush '#FF18A0FB' }
        default { $runs[1].Foreground }
    }
    foreach ($el in $script:selExtra) { $selLayer.Children.Remove($el) }
    $script:selExtra = @()

    # "Geser" and "Per kata" keep one box and slide it to the next phrase
    if ($style -in 'glide', 'word' -and $null -ne $script:selEl) {
        Move-SelFrame $script:selEl $script:selLast $to 280 $script:easeSet['back']
        $script:selLast = $to
        return
    }
    if ($null -ne $script:selEl -and $style -ne 'trail') { $selLayer.Children.Remove($script:selEl) }

    if ($style -eq 'fill') {
        $plate = Add-SelPlate $to[0] $to[1] $to[2] $to[3] '#FFFFFFFF'
        $word = Add-SelText $text.Substring($group.start, $group.end - $group.start) $r[0] $r[1] '#FF111111'
        foreach ($el in $plate, $word) { $el.BeginAnimation([System.Windows.UIElement]::OpacityProperty, (New-Anim 0 1 180)) }
        $script:selExtra = @($plate, $word)
        $ink = New-SelBrush '#FFFFFFFF'
    }

    $box = New-SelFrame $ink $style
    [void]$selLayer.Children.Add($box)
    if ($style -eq 'pop') {
        $from = @(($to[0] + $to[2] * 0.35), ($to[1] + $to[3] * 0.35), ($to[2] * 0.3), ($to[3] * 0.3))
        $ease = $script:easeSet['back']
    }
    if ($style -eq 'tilt') {
        $angle = if ($script:selCount % 2) { -4 } else { 4 }
        $box.RenderTransformOrigin = New-Object System.Windows.Point(0.5, 0.5)
        $turn = New-Object System.Windows.Media.RotateTransform
        $box.RenderTransform = $turn
        $turn.BeginAnimation([System.Windows.Media.RotateTransform]::AngleProperty, (New-Anim (4 * $angle) $angle 420 $script:easeSet['back']))
    }
    Move-SelFrame $box $from $to $ms $ease
    if ($style -in 'cursor', 'figma', 'paper') { $script:selExtra += Add-SelPointer $from $to $ms $ease }
    if ($style -eq 'figma') { $script:selExtra += Add-SelSize $to }
    $script:selEl = $box
    $script:selLast = $to
}
