use v5.40;
use experimental 'class';
use Uji::Draw;
class Uji::Draw::GTK4 v0.0.1 : isa(Uji::Draw) {
    use Affix qw[:memory :types :core];
    my $CAIRO   = 'libcairo.so.2';
    my $PIXBUF  = 'libgdk_pixbuf-2.0.so.0';
    my $GOBJECT = 'libgobject-2.0.so.0';
    my $GTK     = 'libgtk-4.so.1';
    field $cr : param;
    field $state_depth = 0;
    affix $CAIRO,   'cairo_save',                        [ Pointer [Void] ]                                         => Void;
    affix $CAIRO,   'cairo_restore',                     [ Pointer [Void] ]                                         => Void;
    affix $CAIRO,   'cairo_set_antialias',               [ Pointer [Void], Int ]                                    => Void;
    affix $CAIRO,   'cairo_set_line_width',              [ Pointer [Void], Double ]                                 => Void;
    affix $CAIRO,   'cairo_set_fill_rule',               [ Pointer [Void], Int ]                                    => Void;
    affix $CAIRO,   'cairo_set_source_rgba',             [ Pointer [Void], Double, Double, Double, Double ]         => Void;
    affix $CAIRO,   'cairo_new_path',                    [ Pointer [Void] ]                                         => Void;
    affix $CAIRO,   'cairo_close_path',                  [ Pointer [Void] ]                                         => Void;
    affix $CAIRO,   'cairo_move_to',                     [ Pointer [Void], Double, Double ]                         => Void;
    affix $CAIRO,   'cairo_line_to',                     [ Pointer [Void], Double, Double ]                         => Void;
    affix $CAIRO,   'cairo_rectangle',                   [ Pointer [Void], Double, Double, Double, Double ]         => Void;
    affix $CAIRO,   'cairo_arc',                         [ Pointer [Void], Double, Double, Double, Double, Double ] => Void;
    affix $CAIRO,   'cairo_arc_negative',                [ Pointer [Void], Double, Double, Double, Double, Double ] => Void;
    affix $CAIRO,   'cairo_fill',                        [ Pointer [Void] ]                                         => Void;
    affix $CAIRO,   'cairo_stroke',                      [ Pointer [Void] ]                                         => Void;
    affix $CAIRO,   'cairo_paint',                       [ Pointer [Void] ]                                         => Void;
    affix $CAIRO,   'cairo_select_font_face',            [ Pointer [Void], String, Int, Int ]                       => Void;
    affix $CAIRO,   'cairo_set_font_size',               [ Pointer [Void], Double ]                                 => Void;
    affix $CAIRO,   'cairo_text_extents',                [ Pointer [Void], String, Pointer [Void] ]                 => Void;
    affix $CAIRO,   'cairo_show_text',                   [ Pointer [Void], String ]                                 => Void;
    affix $CAIRO,   'cairo_translate',                   [ Pointer [Void], Double, Double ]                         => Void;
    affix $CAIRO,   'cairo_rotate',                      [ Pointer [Void], Double ]                                 => Void;
    affix $CAIRO,   'cairo_scale',                       [ Pointer [Void], Double, Double ]                         => Void;
    affix $CAIRO,   'cairo_pattern_create_linear',       [ Double, Double, Double, Double ]                         => Pointer [Void];
    affix $CAIRO,   'cairo_pattern_add_color_stop_rgba', [ Pointer [Void], Double, Double, Double, Double, Double ] => Void;
    affix $CAIRO,   'cairo_set_source',                  [ Pointer [Void], Pointer [Void] ]                         => Void;
    affix $CAIRO,   'cairo_pattern_destroy',             [ Pointer [Void] ]                                         => Void;
    affix $CAIRO,   'cairo_image_surface_create',        [ Int, Int, Int ]                                          => Pointer [Void];
    affix $CAIRO,   'cairo_create',                      [ Pointer [Void] ]                                         => Pointer [Void];
    affix $CAIRO,   'cairo_destroy',                     [ Pointer [Void] ]                                         => Void;
    affix $CAIRO,   'cairo_surface_destroy',             [ Pointer [Void] ]                                         => Void;
    affix $CAIRO,   'cairo_surface_write_to_png',        [ Pointer [Void], String ]                                 => Int;
    affix $CAIRO,   'cairo_get_target',                  [ Pointer [Void] ]                                         => Pointer [Void];
    affix $PIXBUF,  'gdk_pixbuf_new_from_file',          [ String, Pointer [Void] ]                                 => Pointer [Void];
    affix $PIXBUF,  'gdk_pixbuf_get_width',              [ Pointer [Void] ]                                         => Int;
    affix $PIXBUF,  'gdk_pixbuf_get_height',             [ Pointer [Void] ]                                         => Int;
    affix $GOBJECT, 'g_object_unref',                    [ Pointer [Void] ]                                         => Void;
    affix $GTK,     'gdk_cairo_set_source_pixbuf',       [ Pointer [Void], Pointer [Void], Double, Double ]         => Void;
    ADJUST { cairo_set_antialias( $cr, 0 ) }

    # Convert a base ARGB integer to Cairo's four 0..1 components.
    sub _components ($argb) {
        return ( ( ( $argb >> 16 ) & 0xFF ) / 255, ( ( $argb >> 8 ) & 0xFF ) / 255, ( $argb & 0xFF ) / 255, ( ( $argb >> 24 ) & 0xFF ) / 255 );
    }

    method _source ( $colour = undef, $alpha = undef ) {
        my $argb = $self->_argb( $colour // $self->color, $alpha );
        cairo_set_source_rgba( $cr, _components($argb) );
    }

    method _stroke () {
        cairo_set_line_width( $cr, $self->width + 0.0 );
        cairo_stroke($cr);
    }

    method _font ( $opts = {} ) {
        my $italic = $opts->{italic} ? 1 : 0;
        my $bold   = $opts->{bold}   ? 1 : 0;
        cairo_select_font_face( $cr, $opts->{font} // 'Arial', $italic, $bold );
        cairo_set_font_size( $cr, ( $opts->{size} // 12 ) + 0.0 );
    }

    method _extents ($string) {
        my $buf = malloc(48);
        memcpy( $buf, "\0" x 48, 48 );
        cairo_text_extents( $cr, $string, $buf );
        my @e = unpack( 'd<6', Affix::raw( $buf, 48 ) );
        free($buf);
        return \@e;
    }

    method _load_image ($src) {
        return undef unless defined $src && length $src;
        my $path = "$src";
        my $tmp;
        if ( $src =~ /^data:image\/([A-Za-z0-9.+-]+);base64,(.*)$/s ) {
            my $type   = lc $1;
            my $suffix = $type eq 'png' ? '.png' : $type eq 'jpeg' || $type eq 'jpg' ? '.jpg' : '.img';
            require MIME::Base64;
            require File::Temp;
            my $data = MIME::Base64::decode_base64($2);
            ( my $fh, $tmp ) = File::Temp::tempfile( SUFFIX => $suffix, UNLINK => 0 );
            binmode $fh;
            print {$fh} $data;
            close $fh;
            $path = $tmp;
        }
        my $err = malloc(8);
        memcpy( $err, "\0" x 8, 8 );
        my $pixbuf = gdk_pixbuf_new_from_file( $path, $err );
        free($err);
        unlink $tmp if defined $tmp;
        return $pixbuf || undef;
    }

    method _apply_smoothing () {
        cairo_set_antialias( $cr, $self->antialias ? 0 : 1 );    # DEFAULT / NONE
    }

    method _clear ($hex) {
        cairo_save($cr);
        $self->_source($hex);
        cairo_paint($cr);
        cairo_restore($cr);
    }

    method _line ( $x1, $y1, $x2, $y2 ) {
        cairo_new_path($cr);
        cairo_move_to( $cr, $x1 + 0.0, $y1 + 0.0 );
        cairo_line_to( $cr, $x2 + 0.0, $y2 + 0.0 );
        $self->_source;
        $self->_stroke;
    }

    method _rect ( $x, $y, $rw, $rh ) {
        cairo_new_path($cr);
        cairo_rectangle( $cr, $x + 0.0, $y + 0.0, $rw + 0.0, $rh + 0.0 );
        $self->_source;
        $self->_stroke;
    }

    method _fill_rect ( $x, $y, $rw, $rh ) {
        cairo_new_path($cr);
        cairo_rectangle( $cr, $x + 0.0, $y + 0.0, $rw + 0.0, $rh + 0.0 );
        $self->_source;
        cairo_fill($cr);
    }

    method _path_points ( $pts, $closed = 0 ) {
        cairo_new_path($cr);
        return 0 unless @$pts >= 4 && @$pts % 2 == 0;
        cairo_move_to( $cr, $pts->[0] + 0.0, $pts->[1] + 0.0 );
        for ( my $i = 2; $i < @$pts; $i += 2 ) {
            cairo_line_to( $cr, $pts->[$i] + 0.0, $pts->[ $i + 1 ] + 0.0 );
        }
        cairo_close_path($cr) if $closed;
        return 1;
    }

    method _polyline ($pts) {
        return unless $self->_path_points( $pts, 0 );
        $self->_source;
        $self->_stroke;
    }

    method _polygon ($pts) {
        return unless $self->_path_points( $pts, 1 );
        $self->_source;
        $self->_stroke;
    }

    method _fill_polygon ($pts) {
        return unless $self->_path_points( $pts, 1 );
        cairo_set_fill_rule( $cr, 1 );    # EVEN_ODD, matching GDI+ Alternate
        $self->_source;
        cairo_fill($cr);
        cairo_set_fill_rule( $cr, 0 );
    }

    method _ellipse_path ( $x, $y, $rw, $rh, $start = 0, $sweep = 360, $pie = 0 ) {
        return 0 unless $rw > 0 && $rh > 0;
        cairo_new_path($cr);
        cairo_save($cr);
        cairo_translate( $cr, ( $x + $rw / 2 ) + 0.0, ( $y + $rh / 2 ) + 0.0 );
        cairo_scale( $cr, ( $rw / 2 ) + 0.0, ( $rh / 2 ) + 0.0 );
        cairo_move_to( $cr, 0, 0 ) if $pie;
        my $from = ( $start * 3.141592653589793 / 180 ) + 0.0;
        my $to   = ( ( $start + $sweep ) * 3.141592653589793 / 180 ) + 0.0;

        if ( $sweep >= 0 ) {
            cairo_arc( $cr, 0, 0, 1, $from, $to );
        }
        else {
            cairo_arc_negative( $cr, 0, 0, 1, $from, $to );
        }
        cairo_close_path($cr) if $pie;
        cairo_restore($cr);
        return 1;
    }

    method _ellipse ( $x, $y, $rw, $rh ) {
        return unless $self->_ellipse_path( $x, $y, $rw, $rh );
        $self->_source;
        $self->_stroke;
    }

    method _fill_ellipse ( $x, $y, $rw, $rh ) {
        return unless $self->_ellipse_path( $x, $y, $rw, $rh );
        $self->_source;
        cairo_fill($cr);
    }

    method _arc ( $x, $y, $rw, $rh, $start, $sweep ) {
        return unless $self->_ellipse_path( $x, $y, $rw, $rh, $start, $sweep );
        $self->_source;
        $self->_stroke;
    }

    method _fill_pie ( $x, $y, $rw, $rh, $start, $sweep ) {
        return unless $self->_ellipse_path( $x, $y, $rw, $rh, $start, $sweep, 1 );
        $self->_source;
        cairo_fill($cr);
    }

    method _rounded_path ( $x, $y, $rw, $rh, $r ) {
        cairo_new_path($cr);
        return 0 unless $rw > 0 && $rh > 0;
        if ( $r <= 0 ) {
            cairo_rectangle( $cr, $x + 0.0, $y + 0.0, $rw + 0.0, $rh + 0.0 );
            return 1;
        }
        my $pi = 3.141592653589793;
        cairo_arc( $cr, $x + $rw - $r, $y + $r,       $r, -$pi / 2, 0 );
        cairo_arc( $cr, $x + $rw - $r, $y + $rh - $r, $r, 0,        $pi / 2 );
        cairo_arc( $cr, $x + $r,       $y + $rh - $r, $r, $pi / 2,  $pi );
        cairo_arc( $cr, $x + $r,       $y + $r,       $r, $pi,      $pi * 1.5 );
        cairo_close_path($cr);
        return 1;
    }

    method _rounded_rect ( $x, $y, $rw, $rh, $r ) {
        return unless $self->_rounded_path( $x, $y, $rw, $rh, $r );
        $self->_source;
        $self->_stroke;
    }

    method _fill_rounded_rect ( $x, $y, $rw, $rh, $r ) {
        return unless $self->_rounded_path( $x, $y, $rw, $rh, $r );
        $self->_source;
        cairo_fill($cr);
    }

    method _text ( $str, $x, $y, $opts ) {
        $self->_font($opts);
        my $e     = $self->_extents($str);
        my $box_w = $opts->{w} || $e->[2];
        my $align = $opts->{align} // 'left';
        my $dx    = $align eq 'center' ? ( $box_w - $e->[2] ) / 2 : $align eq 'right' ? $box_w - $e->[2] : 0;
        my $tx    = $x + $dx - $e->[0];
        my $ty    = $y - $e->[1];
        $self->_source( $opts->{color} );
        cairo_new_path($cr);
        cairo_move_to( $cr, $tx + 0.0, $ty + 0.0 );
        cairo_show_text( $cr, $str );

        if ( $opts->{underline} ) {
            cairo_new_path($cr);
            cairo_move_to( $cr, $tx + 0.0, $ty + $e->[3] + 1.0 );
            cairo_line_to( $cr, $tx + $e->[4] + 0.0, $ty + $e->[3] + 1.0 );
            $self->_stroke;
        }
    }

    method _measure_text ( $str, $opts ) {
        $self->_font($opts);
        my $e = $self->_extents($str);
        return ( $e->[2], $e->[3] );
    }

    method _image ( $src, $x, $y, $iw, $ih ) {
        my $pixbuf = $self->_load_image($src) or return;
        my $nw     = gdk_pixbuf_get_width($pixbuf);
        my $nh     = gdk_pixbuf_get_height($pixbuf);
        $iw = $nw unless defined $iw && $iw > 0;
        $ih = $nh unless defined $ih && $ih > 0;
        cairo_save($cr);
        cairo_translate( $cr, $x + 0.0, $y + 0.0 );
        cairo_scale( $cr, $iw / $nw, $ih / $nh );
        gdk_cairo_set_source_pixbuf( $cr, $pixbuf, 0, 0 );
        cairo_new_path($cr);
        cairo_rectangle( $cr, 0, 0, $nw + 0.0, $nh + 0.0 );
        cairo_fill($cr);
        cairo_restore($cr);
        g_object_unref($pixbuf);
    }

    method _image_size ($src) {
        my $pixbuf = $self->_load_image($src);
        return ( 0, 0 ) unless $pixbuf;
        my ( $w, $h ) = ( gdk_pixbuf_get_width($pixbuf), gdk_pixbuf_get_height($pixbuf) );
        g_object_unref($pixbuf);
        return ( $w, $h );
    }

    method _fill_linear_gradient ( $x, $y, $rw, $rh, $from, $to, $angle ) {
        my $rad = ( $angle || 0 ) * 3.141592653589793 / 180;
        my ( $cx, $cy ) = ( $x + $rw / 2, $y + $rh / 2 );
        my ( $dx, $dy ) = ( cos($rad) * $rw / 2, sin($rad) * $rh / 2 );
        my $pattern = cairo_pattern_create_linear( ( $cx - $dx ) + 0.0, ( $cy - $dy ) + 0.0, ( $cx + $dx ) + 0.0, ( $cy + $dy ) + 0.0 );
        return unless $pattern;
        cairo_pattern_add_color_stop_rgba( $pattern, 0, _components( $self->_argb($from) ) );
        cairo_pattern_add_color_stop_rgba( $pattern, 1, _components( $self->_argb($to) ) );
        cairo_save($cr);
        cairo_set_source( $cr, $pattern );
        cairo_new_path($cr);
        cairo_rectangle( $cr, $x + 0.0, $y + 0.0, $rw + 0.0, $rh + 0.0 );
        cairo_fill($cr);
        cairo_restore($cr);
        cairo_pattern_destroy($pattern);
    }
    method _save () { cairo_save($cr); $state_depth++ }

    method _restore () {
        return unless $state_depth > 0;
        cairo_restore($cr);
        $state_depth--;
    }
    method _translate ( $dx, $dy ) { cairo_translate( $cr, $dx + 0.0, $dy + 0.0 ) }
    method _rotate    ($deg)       { cairo_rotate( $cr, $deg * 3.141592653589793 / 180 ) }
    method _scale     ( $sx, $sy ) { cairo_scale( $cr, $sx + 0.0, $sy + 0.0 ) }

    # A detached Cairo context for text measurement outside a paint callback.
    sub measurement_context () {
        my $surface = cairo_image_surface_create( 0, 1, 1 );
        return cairo_create($surface);
    }

    sub release_measurement_context ($context) {
        my $surface = cairo_get_target($context);
        cairo_destroy($context);
        cairo_surface_destroy($surface);
    }
};
1;

=pod

=encoding utf-8

=head1 NAME

Uji::Draw::GTK4 - Cairo backend for the portable drawing vocabulary

=head1 SYNOPSIS

    my $draw = Uji::Draw::GTK4->new( cr => $cairo_context, w => $w, h => $h );
    $draw->clear('#FFFFFF');
    $draw->color('#FF0000');
    $draw->line( 0, 0, $w, $h );

=head1 DESCRIPTION

This backend translates C<Uji::Draw> primitives to Cairo. It is used by L<Uji::Driver::GTK4> for canvas painting and
text measurement. No Cairo type or constant is part of the public drawing API.

PNG files and C<data:image/...;base64,...> URIs are supported. Missing or unreadable images measure as C<(0, 0)> and
draw nothing, matching the GDI+ backend's observable behavior.

=cut
