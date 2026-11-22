use v5.40;
use experimental 'class';
use Uji::Draw;
class Uji::Draw::Win32 v0.0.1 : isa(Uji::Draw) {
    use Affix qw[:memory :types :core];
    field $gc : param;    # raw GpGraphics* handle
    field $state_stack = [];
    affix 'gdiplus', 'GdipGraphicsClear',    [ Pointer [Void], Size_t ]                                           => Int;
    affix 'gdiplus', 'GdipCreatePen1',       [ Size_t, Float, Int, Pointer [Void] ]                               => Int;
    affix 'gdiplus', 'GdipDeletePen',        [ Pointer [Void] ]                                                   => Int;
    affix 'gdiplus', 'GdipCreateSolidFill',  [ Size_t, Pointer [Void] ]                                           => Int;
    affix 'gdiplus', 'GdipDeleteBrush',      [ Pointer [Void] ]                                                   => Int;
    affix 'gdiplus', 'GdipSetSmoothingMode', [ Pointer [Void], Int ]                                              => Int;
    affix 'gdiplus', 'GdipDrawLineI',        [ Pointer [Void], Pointer [Void], Int, Int, Int, Int ]               => Int;
    affix 'gdiplus', 'GdipDrawLinesI',       [ Pointer [Void], Pointer [Void], Pointer [Void], Int ]              => Int;
    affix 'gdiplus', 'GdipDrawRectangleI',   [ Pointer [Void], Pointer [Void], Int, Int, Int, Int ]               => Int;
    affix 'gdiplus', 'GdipFillRectangleI',   [ Pointer [Void], Pointer [Void], Int, Int, Int, Int ]               => Int;
    affix 'gdiplus', 'GdipDrawEllipseI',     [ Pointer [Void], Pointer [Void], Int, Int, Int, Int ]               => Int;
    affix 'gdiplus', 'GdipFillEllipseI',     [ Pointer [Void], Pointer [Void], Int, Int, Int, Int ]               => Int;
    affix 'gdiplus', 'GdipDrawArcI',         [ Pointer [Void], Pointer [Void], Int, Int, Int, Int, Float, Float ] => Int;
    affix 'gdiplus', 'GdipFillPieI',         [ Pointer [Void], Pointer [Void], Int, Int, Int, Int, Float, Float ] => Int;

    # polygons and paths
    affix 'gdiplus', 'GdipDrawPolygonI',    [ Pointer [Void], Pointer [Void], Pointer [Void], Int ]      => Int;
    affix 'gdiplus', 'GdipFillPolygonI',    [ Pointer [Void], Pointer [Void], Pointer [Void], Int, Int ] => Int;
    affix 'gdiplus', 'GdipCreatePath',      [ Int, Pointer [Void] ]                                      => Int;
    affix 'gdiplus', 'GdipAddPathArcI',     [ Pointer [Void], Int, Int, Int, Int, Float, Float ]         => Int;
    affix 'gdiplus', 'GdipAddPathLineI',    [ Pointer [Void], Int, Int, Int, Int ]                       => Int;
    affix 'gdiplus', 'GdipClosePathFigure', [ Pointer [Void] ]                                           => Int;
    affix 'gdiplus', 'GdipDrawPath',        [ Pointer [Void], Pointer [Void], Pointer [Void] ]           => Int;
    affix 'gdiplus', 'GdipFillPath',        [ Pointer [Void], Pointer [Void], Pointer [Void] ]           => Int;
    affix 'gdiplus', 'GdipDeletePath',      [ Pointer [Void] ]                                           => Int;

    # text
    affix 'gdiplus', 'GdipCreateFontFamilyFromName', [ WString, Pointer [Void], Pointer [Void] ]                                        => Int;
    affix 'gdiplus', 'GdipDeleteFontFamily',         [ Pointer [Void] ]                                                                 => Int;
    affix 'gdiplus', 'GdipCreateFont',               [ Pointer [Void], Float, Int, Int, Pointer [Void] ]                                => Int;
    affix 'gdiplus', 'GdipDeleteFont',               [ Pointer [Void] ]                                                                 => Int;
    affix 'gdiplus', 'GdipCreateStringFormat',       [ Int, Int, Pointer [Void] ]                                                       => Int;
    affix 'gdiplus', 'GdipDeleteStringFormat',       [ Pointer [Void] ]                                                                 => Int;
    affix 'gdiplus', 'GdipSetStringFormatAlign',     [ Pointer [Void], Int ]                                                            => Int;
    affix 'gdiplus', 'GdipSetStringFormatLineAlign', [ Pointer [Void], Int ]                                                            => Int;
    affix 'gdiplus', 'GdipDrawString', [ Pointer [Void], WString, Int, Pointer [Void], Pointer [Void], Pointer [Void], Pointer [Void] ] => Int;
    affix 'gdiplus', 'GdipMeasureString',
    [ Pointer [Void], WString, Int, Pointer [Void], Pointer [Void], Pointer [Void], Pointer [Void], Pointer [Void], Pointer [Void] ] => Int;

    # images
    affix 'gdiplus', 'GdipLoadImageFromFile', [ WString, Pointer [Void] ]                            => Int;
    affix 'gdiplus', 'GdipGetImageWidth',     [ Pointer [Void], Pointer [Void] ]                     => Int;
    affix 'gdiplus', 'GdipGetImageHeight',    [ Pointer [Void], Pointer [Void] ]                     => Int;
    affix 'gdiplus', 'GdipDrawImageRectI',    [ Pointer [Void], Pointer [Void], Int, Int, Int, Int ] => Int;
    affix 'gdiplus', 'GdipDisposeImage',      [ Pointer [Void] ]                                     => Int;

    # gradients
    affix 'gdiplus', 'GdipCreateLineBrushI', [ Pointer [Void], Pointer [Void], Size_t, Size_t, Int, Pointer [Void] ] => Int;

    # drawing state and transforms
    affix 'gdiplus', 'GdipSaveGraphics',            [ Pointer [Void], Pointer [Void] ]    => Int;
    affix 'gdiplus', 'GdipRestoreGraphics',         [ Pointer [Void], Size_t ]            => Int;
    affix 'gdiplus', 'GdipTranslateWorldTransform', [ Pointer [Void], Float, Float, Int ] => Int;
    affix 'gdiplus', 'GdipRotateWorldTransform',    [ Pointer [Void], Float, Int ]        => Int;
    affix 'gdiplus', 'GdipScaleWorldTransform',     [ Pointer [Void], Float, Float, Int ] => Int;

    # --- small FFI helpers -------------------------------------------------
    sub _out ( $n = 8 ) {
        my $p = malloc($n);
        memcpy( $p, "\0" x $n, $n );
        return $p;
    }

    sub _ptrval ( $p, $n = 8 ) {
        return $n == 8 ? unpack( 'Q<', Affix::raw( $p, $n ) ) : unpack( 'L<', Affix::raw( $p, $n ) );
    }

    method _pen ( $colour = undef ) {
        my $pp = _out(8);
        GdipCreatePen1( $self->_argb( $colour // $self->color ), $self->width + 0.0, 2, Affix::address($pp) );
        my $pen = _ptrval($pp);
        free($pp);
        return $pen;
    }

    method _brush ( $colour = undef ) {
        my $bp = _out(8);
        GdipCreateSolidFill( $self->_argb( $colour // $self->color ), Affix::address($bp) );
        my $brush = _ptrval($bp);
        free($bp);
        return $brush;
    }

    method _point_buf ($pts) {
        return ( undef, 0 ) unless @$pts >= 4 && @$pts % 2 == 0;
        my $n   = @$pts / 2;
        my $buf = malloc( $n * 8 );
        memcpy( $buf, pack( 'l<*', map { int $_ } @$pts ), $n * 8 );
        return ( $buf, $n );
    }

    method _font ($opts) {
        my $fp = _out(8);
        GdipCreateFontFamilyFromName( $opts->{font} // 'Arial', undef, Affix::address($fp) );
        my $family = _ptrval($fp);
        free($fp);
        return ( undef, undef ) unless $family;
        my $style = 0;
        $style |= 1 if $opts->{bold};
        $style |= 2 if $opts->{italic};
        $style |= 4 if $opts->{underline};
        my $out = _out(8);
        GdipCreateFont( $family, ( $opts->{size} // 12 ) + 0.0, $style, 2, Affix::address($out) );
        my $font = _ptrval($out);
        free($out);

        unless ($font) {
            GdipDeleteFontFamily($family);
            return ( undef, undef );
        }
        return ( $family, $font );
    }

    method _string_format ($opts) {
        my $out = _out(8);
        GdipCreateStringFormat( 0, 0, Affix::address($out) );
        my $fmt = _ptrval($out);
        free($out);
        return undef unless $fmt;
        my $al = $opts->{align} // 'left';
        GdipSetStringFormatAlign( $fmt, $al eq 'center' ? 1 : $al eq 'right' ? 2 : 0 );
        GdipSetStringFormatLineAlign( $fmt, 0 );
        return $fmt;
    }

    method _load_image ($src) {
        return ( undef, undef ) unless defined $src && length $src;
        my $path = $src;
        my $tmp;
        if ( $src =~ /^data:image\/[A-Za-z0-9.+-]+;base64,(.*)$/s ) {
            require MIME::Base64;
            my $data = MIME::Base64::decode_base64($1);
            require File::Temp;
            ( my $fh, $tmp ) = File::Temp::tempfile( SUFFIX => '.img', UNLINK => 0 );
            binmode $fh;
            print {$fh} $data;
            close $fh;
            $path = $tmp;
        }
        my $out = _out(8);
        GdipLoadImageFromFile( $path, Affix::address($out) );
        my $img = _ptrval($out);
        free($out);
        unlink $tmp if defined $tmp;
        return ( $img || undef, undef );
    }

    # --- portable primitives ----------------------------------------------
    method _apply_smoothing () {
        GdipSetSmoothingMode( $gc, $self->antialias ? 4 : 3 );    # AntiAlias / None
    }

    method _clear ($hex) {
        GdipGraphicsClear( $gc, $self->_argb($hex) );
    }

    method _line ( $x1, $y1, $x2, $y2 ) {
        my $pen = $self->_pen;
        return unless $pen;
        GdipDrawLineI( $gc, $pen, int $x1, int $y1, int $x2, int $y2 );
        GdipDeletePen($pen);
    }

    method _polyline ($pts) {
        my ( $buf, $n ) = $self->_point_buf($pts);
        return unless $buf;
        my $pen = $self->_pen;
        GdipDrawLinesI( $gc, $pen, $buf, $n ) if $pen;
        GdipDeletePen($pen)                   if $pen;
        free($buf);
    }

    method _polygon ($pts) {
        my ( $buf, $n ) = $self->_point_buf($pts);
        return unless $buf;
        my $pen = $self->_pen;
        GdipDrawPolygonI( $gc, $pen, $buf, $n ) if $pen;
        GdipDeletePen($pen)                     if $pen;
        free($buf);
    }

    method _fill_polygon ($pts) {
        my ( $buf, $n ) = $self->_point_buf($pts);
        return unless $buf;
        my $brush = $self->_brush;
        GdipFillPolygonI( $gc, $brush, $buf, $n, 0 ) if $brush;
        GdipDeleteBrush($brush)                      if $brush;
        free($buf);
    }

    method _rect ( $x, $y, $rw, $rh ) {
        my $pen = $self->_pen;
        return unless $pen;
        GdipDrawRectangleI( $gc, $pen, int $x, int $y, int $rw, int $rh );
        GdipDeletePen($pen);
    }

    method _fill_rect ( $x, $y, $rw, $rh ) {
        my $brush = $self->_brush;
        return unless $brush;
        GdipFillRectangleI( $gc, $brush, int $x, int $y, int $rw, int $rh );
        GdipDeleteBrush($brush);
    }

    method _ellipse ( $x, $y, $rw, $rh ) {
        my $pen = $self->_pen;
        return unless $pen;
        GdipDrawEllipseI( $gc, $pen, int $x, int $y, int $rw, int $rh );
        GdipDeletePen($pen);
    }

    method _fill_ellipse ( $x, $y, $rw, $rh ) {
        my $brush = $self->_brush;
        return unless $brush;
        GdipFillEllipseI( $gc, $brush, int $x, int $y, int $rw, int $rh );
        GdipDeleteBrush($brush);
    }

    method _arc ( $x, $y, $rw, $rh, $start, $sweep ) {
        my $pen = $self->_pen;
        return unless $pen;
        GdipDrawArcI( $gc, $pen, int $x, int $y, int $rw, int $rh, $start + 0.0, $sweep + 0.0 );
        GdipDeletePen($pen);
    }

    method _fill_pie ( $x, $y, $rw, $rh, $start, $sweep ) {
        my $brush = $self->_brush;
        return unless $brush;
        GdipFillPieI( $gc, $brush, int $x, int $y, int $rw, int $rh, $start + 0.0, $sweep + 0.0 );
        GdipDeleteBrush($brush);
    }

    method _rounded_path ( $x, $y, $rw, $rh, $r ) {
        my $out = _out(8);
        GdipCreatePath( 0, Affix::address($out) );
        my $path = _ptrval($out);
        free($out);
        return undef unless $path;
        my $d = int( $r * 2 );
        my ( $ix, $iy, $iw, $ih ) = ( int $x, int $y, int $rw, int $rh );
        GdipAddPathArcI( $path, $ix,            $iy,            $d, $d, 180, 90 );
        GdipAddPathArcI( $path, $ix + $iw - $d, $iy,            $d, $d, 270, 90 );
        GdipAddPathArcI( $path, $ix + $iw - $d, $iy + $ih - $d, $d, $d, 0,   90 );
        GdipAddPathArcI( $path, $ix,            $iy + $ih - $d, $d, $d, 90,  90 );
        GdipClosePathFigure($path);
        return $path;
    }

    method _rounded_rect ( $x, $y, $rw, $rh, $r ) {
        my $path = $self->_rounded_path( $x, $y, $rw, $rh, $r ) or return;
        my $pen  = $self->_pen;
        GdipDrawPath( $gc, $pen, $path ) if $pen;
        GdipDeletePen($pen)              if $pen;
        GdipDeletePath($path);
    }

    method _fill_rounded_rect ( $x, $y, $rw, $rh, $r ) {
        my $path  = $self->_rounded_path( $x, $y, $rw, $rh, $r ) or return;
        my $brush = $self->_brush;
        GdipFillPath( $gc, $brush, $path ) if $brush;
        GdipDeleteBrush($brush)            if $brush;
        GdipDeletePath($path);
    }

    method _text ( $str, $x, $y, $opts ) {
        my ( $family, $font ) = $self->_font($opts);
        return unless $font;
        my $fmt   = $self->_string_format($opts);
        my $brush = $self->_brush( $opts->{color} );
        my $rect  = _out(16);
        memcpy( $rect, pack( 'f<4', $x, $y, $opts->{w}, $opts->{h} ), 16 );
        GdipDrawString( $gc, $str, -1, $font, $rect, $fmt, $brush ) if $fmt && $brush;
        free($rect);
        GdipDeleteStringFormat($fmt) if $fmt;
        GdipDeleteBrush($brush)      if $brush;
        GdipDeleteFont($font);
        GdipDeleteFontFamily($family);
    }

    method _measure_text ( $str, $opts ) {
        my ( $family, $font ) = $self->_font($opts);
        return ( 0, 0 ) unless $font;
        my $fmt    = $self->_string_format($opts);
        my $layout = _out(16);
        my $bound  = _out(16);
        memcpy( $layout, pack( 'f<4', 0, 0, 10000, 10000 ), 16 );
        my $cp    = _out(4);
        my $lines = _out(4);
        GdipMeasureString( $gc, $str, -1, $font, $layout, $fmt, $bound, $cp, $lines ) if $fmt;
        my @b = unpack( 'f<4', Affix::raw( $bound, 16 ) );
        free($layout);
        free($bound);
        free($cp);
        free($lines);
        GdipDeleteStringFormat($fmt) if $fmt;
        GdipDeleteFont($font);
        GdipDeleteFontFamily($family);
        return ( $b[2], $b[3] );
    }

    method _image ( $src, $x, $y, $iw, $ih ) {
        my ($img) = $self->_load_image($src);
        return unless $img;
        my ( $nw, $nh ) = ( $iw, $ih );
        unless ( defined $nw && defined $nh && $nw > 0 && $nh > 0 ) {
            my $wp = _out(4);
            my $hp = _out(4);
            GdipGetImageWidth( $img, Affix::address($wp) );
            GdipGetImageHeight( $img, Affix::address($hp) );
            $nw = _ptrval( $wp, 4 ) unless defined $nw && $nw > 0;
            $nh = _ptrval( $hp, 4 ) unless defined $nh && $nh > 0;
            free($wp);
            free($hp);
        }
        GdipDrawImageRectI( $gc, $img, int $x, int $y, int $nw, int $nh );
        GdipDisposeImage($img);
    }

    method _image_size ($src) {
        my ($img) = $self->_load_image($src);
        return ( 0, 0 ) unless $img;
        my $wp = _out(4);
        my $hp = _out(4);
        GdipGetImageWidth( $img, Affix::address($wp) );
        GdipGetImageHeight( $img, Affix::address($hp) );
        my ( $iw, $ih ) = ( _ptrval( $wp, 4 ), _ptrval( $hp, 4 ) );
        free($wp);
        free($hp);
        GdipDisposeImage($img);
        return ( $iw, $ih );
    }

    method _fill_linear_gradient ( $x, $y, $rw, $rh, $from, $to, $angle ) {
        my $rad = ( $angle || 0 ) * 3.141592653589793 / 180;
        my ( $cx, $cy ) = ( $x + $rw / 2, $y + $rh / 2 );
        my ( $dx, $dy ) = ( cos($rad) * $rw / 2, sin($rad) * $rh / 2 );
        my $p1 = _out(8);
        my $p2 = _out(8);
        memcpy( $p1, pack( 'l<2', int( $cx - $dx ), int( $cy - $dy ) ), 8 );
        memcpy( $p2, pack( 'l<2', int( $cx + $dx ), int( $cy + $dy ) ), 8 );
        my $out = _out(8);
        GdipCreateLineBrushI( $p1, $p2, $self->_argb($from), $self->_argb($to), 0, Affix::address($out) );
        my $brush = _ptrval($out);
        free($p1);
        free($p2);
        free($out);
        return unless $brush;
        GdipFillRectangleI( $gc, $brush, int $x, int $y, int $rw, int $rh );
        GdipDeleteBrush($brush);
    }

    method _save () {
        my $p = _out(8);
        GdipSaveGraphics( $gc, Affix::address($p) );
        push @$state_stack, _ptrval($p);
        free($p);
    }

    method _restore () {
        my $state = pop @$state_stack;
        return unless defined $state;
        GdipRestoreGraphics( $gc, $state );
    }
    method _translate ( $dx, $dy ) { GdipTranslateWorldTransform( $gc, $dx + 0.0, $dy + 0.0, 1 ) }
    method _rotate    ($deg)       { GdipRotateWorldTransform( $gc, $deg + 0.0, 1 ) }
    method _scale     ( $sx, $sy ) { GdipScaleWorldTransform( $gc, $sx + 0.0, $sy + 0.0, 1 ) }
};
1;
