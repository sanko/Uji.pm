use v5.40;
use experimental 'class';
class Uji::Draw v0.0.1 {

    # Platform-neutral 2D drawing surface. Implementations translate this
    # vocabulary to GDI+, Cairo, Quartz, etc. No backend concept appears here.
    field $w : param;    # surface width
    field $h : param;    # surface height
    field $color = '#000000';
    field $width = 1;
    field $alpha = 255;
    field $aa    = 1;
    method size () { return ( $w, $h ) }
    method color ( $c = undef ) { $color = $c if defined $c; return $color }
    method width ( $n = undef ) { $width = $n if defined $n; return $width }

    method alpha ( $n = undef ) {
        if ( defined $n ) {
            $n     = 0   if $n < 0;
            $n     = 255 if $n > 255;
            $alpha = int $n;
        }
        return $alpha;
    }

    method antialias ( $yes = undef ) {
        if ( defined $yes ) {
            $aa = $yes ? 1 : 0;
            $self->_apply_smoothing;
        }
        return $aa;
    }

    # '#RRGGBB' (or '#RGB') -> opaque ARGB integer. An explicit alpha always
    # wins; otherwise the surface's current alpha setting is used.
    method _argb ( $hex, $alpha_override = undef ) {
        my $h = $hex // '#000000';
        $h =~ s/^#//;
        $h = join '', map { $_ x 2 } split //, $h if length($h) == 3;
        $h = substr( $h, 0, 6 );
        my $a = $alpha_override // $self->alpha;
        return ( $a << 24 ) | ( hex($h) & 0xFFFFFF );
    }

    # Accept either [ [x,y], [x,y] ... ] or a flat ( x, y, x, y ... ) list and
    # normalise to a flat arrayref for the backend.
    method _points (@args) {
        if ( @args == 1 && ref $args[0] eq 'ARRAY' ) {
            my @flat;
            for my $p ( @{ $args[0] } ) {
                push @flat, ref $p eq 'ARRAY' ? @$p : ();
            }
            return \@flat;
        }
        return \@args;
    }
    method clear        ( $hex = undef )                     { $self->_clear( $hex // $color ) }
    method line         ( $x1, $y1, $x2, $y2 )               { $self->_line( $x1, $y1, $x2, $y2 ) }
    method rect         ( $x, $y, $rw, $rh )                 { $self->_rect( $x, $y, $rw, $rh ) }
    method fill_rect    ( $x, $y, $rw, $rh )                 { $self->_fill_rect( $x, $y, $rw, $rh ) }
    method ellipse      ( $x, $y, $rw, $rh )                 { $self->_ellipse( $x, $y, $rw, $rh ) }
    method fill_ellipse ( $x, $y, $rw, $rh )                 { $self->_fill_ellipse( $x, $y, $rw, $rh ) }
    method arc          ( $x, $y, $rw, $rh, $start, $sweep ) { $self->_arc( $x, $y, $rw, $rh, $start, $sweep ) }
    method fill_pie     ( $x, $y, $rw, $rh, $start, $sweep ) { $self->_fill_pie( $x, $y, $rw, $rh, $start, $sweep ) }

    # Multi-segment and closed shapes.
    method polyline     (@pts) { my $p = $self->_points(@pts); $self->_polyline($p) }
    method polygon      (@pts) { my $p = $self->_points(@pts); $self->_polygon($p) }
    method fill_polygon (@pts) { my $p = $self->_points(@pts); $self->_fill_polygon($p) }

    # Rounded rectangles. Radius is clamped to half the smaller dimension.
    method rounded_rect (@args) {
        my ( $x, $y, $rw, $rh, $r ) = @args;
        $r //= 8;
        my $max = ( $rw < $rh ? $rw : $rh ) / 2;
        $r = $max if $r > $max;
        $r = 0    if $r < 0;
        $self->_rounded_rect( $x, $y, $rw, $rh, $r );
    }

    method fill_rounded_rect (@args) {
        my ( $x, $y, $rw, $rh, $r ) = @args;
        $r //= 8;
        my $max = ( $rw < $rh ? $rw : $rh ) / 2;
        $r = $max if $r > $max;
        $r = 0    if $r < 0;
        $self->_fill_rounded_rect( $x, $y, $rw, $rh, $r );
    }

    # Text. Options: font, size, bold, italic, underline, color, align,
    # w, h (layout box; defaults to the remaining surface).
    method text ( $string, $x, $y, %opts ) {
        $opts{color} //= $color;
        $opts{align} //= 'left';
        $opts{size}  //= 12;
        $opts{w}     //= $w - $x;
        $opts{h}     //= $h - $y;
        $opts{w} = 0 if $opts{w} < 0;
        $opts{h} = 0 if $opts{h} < 0;
        $self->_text( '' . $string, $x, $y, \%opts );
    }

    method measure_text ( $string, %opts ) {
        $opts{size} //= 12;
        return $self->_measure_text( '' . $string, \%opts );
    }

    # Images. src may be a path or a data: URI decoded by the backend.
    method image ( $src, $x, $y, $iwidth = undef, $iheight = undef ) {
        $self->_image( $src, $x, $y, $iwidth, $iheight );
    }
    method image_size ($src) { return $self->_image_size($src) }

    # Linear gradient fill. Angle in degrees: 0 = left-to-right,
    # 90 = top-to-bottom. Colours are '#RRGGBB' strings.
    method fill_linear_gradient ( $x, $y, $rw, $rh, $from, $to, $angle = 0 ) {
        $self->_fill_linear_gradient( $x, $y, $rw, $rh, $from, $to, $angle );
    }

    # Drawing state and transforms (no backend concept exposed).
    method save ()    { $self->_save }
    method restore () { $self->_restore }
    method translate ( $dx, $dy ) { $self->_translate( $dx, $dy ) }
    method rotate    ($deg)       { $self->_rotate($deg) }
    method scale     ( $sx, $sy ) { $self->_scale( $sx, $sy ) }
    method _apply_smoothing () { }
    method _clear                ($hex)                                   { die ref($self) . ' must implement _clear' }
    method _line                 ( $x1, $y1, $x2, $y2 )                   { die ref($self) . ' must implement _line' }
    method _rect                 ( $x, $y, $rw, $rh )                     { die ref($self) . ' must implement _rect' }
    method _fill_rect            ( $x, $y, $rw, $rh )                     { die ref($self) . ' must implement _fill_rect' }
    method _ellipse              ( $x, $y, $rw, $rh )                     { die ref($self) . ' must implement _ellipse' }
    method _fill_ellipse         ( $x, $y, $rw, $rh )                     { die ref($self) . ' must implement _fill_ellipse' }
    method _arc                  ( $x, $y, $rw, $rh, $start, $sweep )     { die ref($self) . ' must implement _arc' }
    method _fill_pie             ( $x, $y, $rw, $rh, $start, $sweep )     { die ref($self) . ' must implement _fill_pie' }
    method _polyline             ($pts)                                   { die ref($self) . ' must implement _polyline' }
    method _polygon              ($pts)                                   { die ref($self) . ' must implement _polygon' }
    method _fill_polygon         ($pts)                                   { die ref($self) . ' must implement _fill_polygon' }
    method _rounded_rect         ( $x, $y, $rw, $rh, $r )                 { die ref($self) . ' must implement _rounded_rect' }
    method _fill_rounded_rect    ( $x, $y, $rw, $rh, $r )                 { die ref($self) . ' must implement _fill_rounded_rect' }
    method _text                 ( $str, $x, $y, $opts )                  { die ref($self) . ' must implement _text' }
    method _measure_text         ( $str, $opts )                          { die ref($self) . ' must implement _measure_text' }
    method _image                ( $src, $x, $y, $iw, $ih )               { die ref($self) . ' must implement _image' }
    method _image_size           ($src)                                   { die ref($self) . ' must implement _image_size' }
    method _fill_linear_gradient ( $x, $y, $rw, $rh, $from, $to, $angle ) { die ref($self) . ' must implement _fill_linear_gradient' }
    method _save ()    { die ref($self) . ' must implement _save' }
    method _restore () { die ref($self) . ' must implement _restore' }
    method _translate ( $dx, $dy ) { die ref($self) . ' must implement _translate' }
    method _rotate    ($deg)       { die ref($self) . ' must implement _rotate' }
    method _scale     ( $sx, $sy ) { die ref($self) . ' must implement _scale' }
};
1;
