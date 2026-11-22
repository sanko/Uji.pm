use v5.40;
use experimental 'class';
class Uji::Layout v0.0.1 {
    field $driver : param : reader;

    # Checks whether a node is a structural container
    method _is_container ($type) {
        return $type eq 'column'   ||
            $type eq 'row'         ||
            $type eq 'group_box'   ||
            $type eq 'scroll_view' ||
            $type eq 'split_view'  ||
            $type eq 'tab_panel'   ||
            $type eq 'tree_view'   ||
            $type eq 'list_view'   ||
            $type eq 'calendar'    ||
            $type eq 'overlay';
    }

    sub _clamp ( $v, $min, $max ) {
        $v = $min if $min && $v < $min;
        $v = $max if $max && $v > $max;
        return $v;
    }

    sub _align_frac ($policy) {
        return 0.5 if defined $policy && $policy eq 'center';
        return 1.0 if defined $policy && $policy eq 'end';
        return 0;
    }

    # Alignment for one axis, falling back to the legacy single-axis align_self override
    method _align ( $node, $axis ) {
        my $p = $node->align_policy($axis);
        return $p                if defined $p;
        return $node->align_self if defined $node->align_self;
        return undef;
    }

    method _cross_size ( $node, $axis, $cell ) {
        my $align = $self->_align( $node, $axis );
        return $cell if defined $align && $align eq 'stretch';
        if ( $axis eq 'w' ) {
            return _clamp( $node->w, $node->min_w, $node->max_w ) if $node->w;
            my ( $nw, undef ) = $self->_natural($node);
            my $fw = $node->fit_policy('w');
            return defined $fw && $fw eq 'content' ? $nw : $cell;
        }
        return _clamp( $node->h, $node->min_h, $node->max_h ) if $node->h;
        my ( undef, $nh ) = $self->_natural($node);
        my $fh = $node->fit_policy('h');
        my $fill_h
            = defined $fh &&
            $fh eq 'fill' ? 1 : defined $fh &&
            $fh eq 'content' ? 0 : ( $self->_is_container( $node->type ) || $node->type eq 'spacer' || $node->type eq 'separator' ) ? 1 : 0;
        return $fill_h ? $cell : $nh;
    }

    method _natural ($node) {
        my ( $w, $h ) = $self->_intrinsic($node);
        $w = $node->w if $node->w;
        $h = $node->h if $node->h;
        $w = _clamp( $w, $node->min_w, $node->max_w );
        $h = _clamp( $h, $node->min_h, $node->max_h );
        return ( $w, $h );
    }

    # Natural (content) size of a node measured through the driver
    method _intrinsic ($node) {
        my $t = $node->type;
        if ( $t eq 'spacer' ) {
            my $w = $node->w || $node->min_w || ( $node->flex > 0 ? 20 : 0 );
            my $h = $node->h || $node->min_h || 0;
            return ( $w, $h );
        }
        if ( $t eq 'separator' ) {
            my $vert = ( $node->can('orientation') ? ( $node->orientation // 'horizontal' ) : 'horizontal' ) eq 'vertical';
            return $vert ? ( 3, 0 ) : ( 0, 3 );
        }
        if ( $t eq 'canvas' ) {
            return ( $node->w || 200, $node->h || 100 );
        }
        if ( $t eq 'overlay' ) {
            my $children = $self->_children_of($node);
            my $pad      = $node->can('padding') ? $node->padding : 0;
            my ( $max_w, $max_h ) = ( 0, 0 );
            for my $child (@$children) {
                my ( $cw, $ch ) = $self->_natural($child);
                $max_w = $cw if $cw > $max_w;
                $max_h = $ch if $ch > $max_h;
            }
            return ( $max_w + ( $pad * 2 ), $max_h + ( $pad * 2 ) );
        }
        if ( $t eq 'scroll_view' ) {
            my $children = $self->_children_of($node);
            my $child    = @$children ? $children->[0] : undef;
            return ( $node->w || 320, $node->h || 240 ) unless $child;
            my ( $nw, $nh ) = $self->_natural($child);
            return ( $node->w || $nw, $node->h || $nh );
        }
        if ( $t eq 'split_view' ) {
            my $children = $self->_children_of($node);
            return ( 100, 100 ) unless @$children;
            my $vertical = ( $node->can('orientation') ? $node->orientation : 'horizontal' ) ne 'horizontal';
            my $bar      = $node->can('splitter_size') ? ( $node->splitter_size // 6 ) : 6;
            my ( $w, $h ) = ( 0, 0 );
            for my $child (@$children) {
                my ( $cw, $ch ) = $self->_natural($child);
                if   ($vertical) { $h += $ch; $w = $cw if $cw > $w; }
                else             { $w += $cw; $h = $ch if $ch > $h; }
            }
            return $vertical ? ( $w, $h + $bar ) : ( $w + $bar, $h );
        }
        if ( $t eq 'tab_panel' ) {
            my $pad   = $node->can('padding') ? $node->padding : 10;
            my $hdr_h = 32;
            my ( $cw, $ch ) = ( 0, 0 );
            my @labels;
            if ( $node->can('active_tab') ) {
                my $at = $node->active_tab;
                if ( $at && $at->child ) {
                    ( $cw, $ch ) = $self->_natural( $at->child );
                }
                @labels = map { $_->label } @{ $node->tabs // [] };
            }
            elsif ( $node->can('panels') ) {
                for my $p ( @{ $node->panels // [] } ) {
                    my $child = ref $p eq 'HASH' ? $p->{child}                          : $p->[1];
                    my $label = ref $p eq 'HASH' ? ( $p->{title} // $p->{label} // '' ) : ( $p->[0] // '' );
                    push @labels, $label;
                    if ($child) {
                        my ( $nw, $nh ) = $self->_natural($child);
                        $cw = $nw if $nw > $cw;
                        $ch = $nh if $nh > $ch;
                    }
                }
            }
            my $headers_w = 0;
            for my $label (@labels) {
                my $lw = $driver && $driver->can('measure_text') ? ( $driver->measure_text( $label // '' ) )[0] : length( $label // '' ) * 8;
                $headers_w += $lw + 24;
            }
            my $w = ( $cw > $headers_w ? $cw : $headers_w ) + ( $pad * 2 );
            my $h = $ch + $hdr_h + ( $pad * 2 );
            return ( $w, $h );
        }
        if ( $t eq 'group_box' ) {
            my $children = $self->_children_of($node);
            my $pad      = $node->can('padding') ? $node->padding         : 0;
            my $spc      = $node->can('spacing') ? $node->spacing         : 0;
            my $label    = $node->can('label')   ? ( $node->label // '' ) : '';
            my ( $lw, $lh ) = $driver && $driver->can('measure_text') ? $driver->measure_text($label) : ( length($label) * 8, 16 );
            my ( $max_w, $h ) = ( 0, $pad * 2 + 16 );
            for my $i ( 0 .. $#$children ) {
                my ( $cw, $ch ) = $self->_natural( $children->[$i] );
                $max_w = $cw if $cw > $max_w;
                $h += $ch;
                $h += $spc if $i < $#$children;
            }
            $max_w = $lw + 32 if $max_w < $lw + 32;
            return ( $max_w + ( $pad * 2 ), $h );
        }
        if ( $t eq 'list_view' ) {
            my $total_w = 0;
            for my $col ( @{ $node->columns // [] } ) {
                $total_w += $col->{width} // 100;
            }
            $total_w += 24;
            $total_w = 260 if $total_w < 260;
            my $h = $node->h || 220;
            return ( $total_w, $h );
        }
        if ( $t eq 'tree_view' ) {
            my $nodes = $node->nodes // [];
            my @stack = map { [ $_, 0 ] } reverse @$nodes;
            my ( $w, $h ) = ( 240, 0 );
            while (@stack) {
                my ( $item, $depth ) = @{ pop @stack };
                my $label = ref $item eq 'HASH' ? ( $item->{label} // $item->{value} // '' ) : '' . ( $item // '' );
                my ( $lw, $lh ) = $driver && $driver->can('measure_text') ? $driver->measure_text($label) : ( length($label) * 8, 16 );
                my $row_w = ( $depth * 20 ) + $lw + 40;
                $w = $row_w if $row_w > $w;
                $h += ( $lh > 20 ? $lh : 20 ) + 2;
                my $kids = ref $item eq 'HASH' ? ( $item->{children} // $item->{nodes} // [] ) : [];
                push @stack, map { [ $_, $depth + 1 ] } reverse @$kids;
            }
            $h = 220 if $h < 220;
            return ( $w, $node->h || $h );
        }
        if ( $t eq 'progress_bar' ) { return ( 160, 20 ) }
        if ( $t eq 'text' || $t eq 'status_text' ) {
            my $label = '' . ( $node->label // '' );
            my @lines = split /\n/, $label, -1;
            @lines = ('') unless @lines;
            my $max_w   = 0;
            my $total_h = 0;
            for my $line (@lines) {
                my ( $lw, $lh )
                    = $driver && $driver->can('measure_text') ? $driver->measure_text( length($line) ? $line : ' ' ) : ( length($line) * 8, 16 );
                $max_w = $lw if $lw > $max_w;
                $total_h += ( $lh < 16 ? 16 : $lh );
            }
            return ( $max_w, $total_h || 16 );
        }
        if ( $t eq 'button' || $t eq 'checkbox' || $t eq 'radio' || $t eq 'toggle_switch' || $t eq 'toggle_button' ) {
            my $label = '' . ( $node->label // '' );
            my ( $tw, $th ) = $driver && $driver->can('measure_text') ? $driver->measure_text($label) : ( length($label) * 8, 16 );
            my %default_chrome = (
                button        => [ 24, 10, 26 ],
                checkbox      => [ 24, 4,  22 ],
                radio         => [ 24, 4,  22 ],
                toggle_switch => [ 34, 10, 0 ],
                toggle_button => [ 34, 10, 0 ]
            );
            my ( $pad_w, $pad_h, $min_h )
                = $driver && $driver->can('control_chrome') ? $driver->control_chrome($t) : @{ $default_chrome{$t} // [ 0, 0, 0 ] };
            $tw += $pad_w;
            $th += $pad_h;
            $th = $min_h if $min_h && $th < $min_h;
            return ( $tw, $th );
        }
        if ( $t eq 'text_input' || $t eq 'password' ) {
            my $val = '' . ( $node->value // '' );
            my $tw  = length $val ? ( $driver && $driver->can('measure_text') ? ( $driver->measure_text($val) )[0] : length($val) * 8 ) : 80;
            $tw += 16;
            if ( $t eq 'text_input' && $node->can('multiline') && $node->multiline ) {
                my $lines = () = ( $val =~ /\n/g );
                $lines++;
                $lines = 3 if $lines < 3;
                return ( $tw < 80 ? 80 : $tw, $lines * 20 );
            }
            return ( $tw < 80 ? 80 : $tw, 24 );
        }
        if ( $t eq 'multiline_text' ) {
            my $val = '' . ( $node->value // '' );
            my ( $w, $lines ) = ( 80, ( $val =~ tr/\n// ) + 1 );
            for my $line ( split /\n/, $val ) {
                my ($tw) = $driver && $driver->can('measure_text') ? $driver->measure_text($line) : ( length($line) * 8, 16 );
                $w = $tw if $tw > $w;
            }
            $lines = 3 if $lines < 3;
            return ( ( $w + 16 ) < 80 ? 80 : $w + 16, $lines * 20 );
        }
        if ( $t eq 'combo_box' || $t eq 'list_box' ) {
            my $opts = $node->options;
            my $w    = 0;
            for my $o (@$opts) {
                my $l = '' . ( $o->{label} // $o->{value} // '' );
                my ($tw) = $driver && $driver->can('measure_text') ? $driver->measure_text($l) : ( length($l) * 8, 16 );
                $w = $tw if $tw > $w;
            }
            my $n = @$opts <= 6 ? @$opts : 6;
            if ( $t eq 'combo_box' ) {
                return ( ( $w + 40 ) < 100 ? 100 : $w + 40, 24 );
            }
            my $rows = $node->can('rows') && $node->rows ? $node->rows : $n;
            return ( ( $w + 16 ) < 100 ? 100 : $w + 16, ( $rows * 18 ) + 4 );
        }
        if ( $t eq 'spin_box' ) {
            my $val = '' . ( $node->value // '' );
            my $tw  = length $val ? ( $driver && $driver->can('measure_text') ? ( $driver->measure_text($val) )[0] : length($val) * 8 ) : 80;
            $tw += 40;
            return ( $tw < 80 ? 80 : $tw, 24 );
        }
        if ( $t eq 'date_picker' ) {
            return ( 140, 24 );
        }
        if ( $t eq 'slider' ) {
            my $vert = $node->can('orientation') && ( $node->orientation // '' ) eq 'vertical';
            return $vert ? ( 26, 120 ) : ( 120, 26 );
        }
        if ( $t eq 'column' || $t eq 'radio_group' ) {
            my $children = $self->_children_of($node);
            my $pad      = $node->can('padding') ? $node->padding : 0;
            my $spc      = $node->can('spacing') ? $node->spacing : 0;
            my ( $max_w, $h ) = ( 0, $pad * 2 );
            for my $i ( 0 .. $#$children ) {
                my ( $cw, $ch ) = $self->_natural( $children->[$i] );
                $max_w = $cw if $cw > $max_w;
                $h += $ch;
                $h += $spc if $i < $#$children;
            }
            return ( $max_w + ( $pad * 2 ), $h );
        }
        if ( $t eq 'row' ) {
            my $children = $self->_children_of($node);
            my $pad      = $node->can('padding') ? $node->padding : 0;
            my $spc      = $node->can('spacing') ? $node->spacing : 0;
            my ( $w, $max_h ) = ( $pad * 2, 0 );
            for my $i ( 0 .. $#$children ) {
                my ( $cw, $ch ) = $self->_natural( $children->[$i] );
                $max_h = $ch if $ch > $max_h;
                $w += $cw;
                $w += $spc if $i < $#$children;
            }
            return ( $w, $max_h + ( $pad * 2 ) );
        }
        if ( $t eq 'calendar' ) {
            return ( 232, 200 );
        }
        return ( 100, 30 );
    }

    method _children_of ($node) {
        return $node->children // [];
    }

    method compute ( $node, $start_x = 0, $start_y = 0, $avail_w = 800, $avail_h = 600, $main = 'h' ) {
        my ( $w, $h );
        if ( $node->type eq 'window' ) {
            if ( $node->bw && $node->bh ) {
                $w = $node->bw;
                $h = $node->bh;
            }
            elsif ( $node->child ) {
                my ( $cw, $ch ) = $self->_natural( $node->child );
                $w = $node->w || ( $cw < 320 ? 320 : $cw );
                $h = $node->h || ( $ch < 180 ? 180 : $ch );
            }
            else {
                $w = $node->w || $avail_w;
                $h = $node->h || $avail_h;
            }
        }
        else {
            my $is_container = $self->_is_container( $node->type );
            my ( $nw, $nh ) = $self->_natural($node);
            my $fw = $node->fit_policy('w');
            $w = $node->w ? $node->w : defined $fw && $fw eq 'content' ? $nw : $avail_w;
            $w = _clamp( $w, $node->min_w, $node->max_w );
            my $fh   = $node->fit_policy('h');
            my $flex = $node->flex // 0;
            my $fill_h
                = ( $main eq 'h' && $flex > 0 ) ? 1 : defined $fh &&
                $fh eq 'fill'                   ? 1 : defined $fh &&
                $fh eq 'content'                ? 0 : ( $is_container || $node->type eq 'spacer' || $node->type eq 'separator' ) ? 1 : 0;
            $h = $node->h ? $node->h : $fill_h ? $avail_h : $nh;
            $h = _clamp( $h, $node->min_h, $node->max_h );
        }
        $node->set_bounds( $start_x, $start_y, $w, $h );
        if ( $node->type eq 'window' ) {
            $self->compute( $node->child, 0, 0, $w, $h, 'h' ) if $node->child;
        }
        elsif ( $node->type eq 'scroll_view' ) {
            my $children = $self->_children_of($node);
            my $child    = @$children ? $children->[0] : undef;
            if ($child) {
                my ( $cw, $ch ) = $self->_natural($child);
                if ( $node->can('orientation') && ( $node->orientation // 'vertical' ) eq 'vertical' ) {
                    my $viewport_w = $w > 18 ? $w - 18 : $w;
                    $cw = $viewport_w if $cw < $viewport_w;
                }
                if ( $node->can('set_content_size') ) {
                    $node->set_content_size( $cw, $ch );
                }
                $self->compute( $child, 0, 0, $cw, $ch, 'h' );
            }
        }
        elsif ( $node->type eq 'split_view' ) {
            $self->_layout_split( $node, $start_x, $start_y, $w, $h );
        }
        elsif ( $node->type eq 'tab_panel' ) {
            $self->_layout_tab( $node, $start_x, $start_y, $w, $h );
        }
        elsif ( $node->type eq 'group_box' ) {
            $self->_layout_group_box( $node, $start_x, $start_y, $w, $h );
        }
        elsif ( $node->type eq 'column' || $node->type eq 'radio_group' ) {
            $self->_layout_flex( $node, 'vertical', $start_x, $start_y, $w, $h );
        }
        elsif ( $node->type eq 'row' ) {
            $self->_layout_flex( $node, 'horizontal', $start_x, $start_y, $w, $h );
        }
        elsif ( $node->type eq 'calendar' ) {
            $self->_layout_flex( $node, 'vertical', $start_x, $start_y, $w, $h );
        }
        elsif ( $node->type eq 'overlay' ) {
            $self->_layout_overlay( $node, $start_x, $start_y, $w, $h );
        }
    }

    method _layout_overlay ( $node, $x, $y, $w, $h ) {
        my $children = $self->_children_of($node);
        return unless @$children;
        my $pad = $node->can('padding') ? $node->padding : 0;
        my $ix  = $x + $pad;
        my $iy  = $y + $pad;
        my $iw  = $w - ( $pad * 2 );
        my $ih  = $h - ( $pad * 2 );
        $iw = 0 if $iw < 0;
        $ih = 0 if $ih < 0;

        for my $child (@$children) {
            my $cw = $self->_cross_size( $child, 'w', $iw );
            my $ch = $self->_cross_size( $child, 'h', $ih );
            my $ox = int( _align_frac( $self->_align( $child, 'w' ) ) * ( $iw - $cw ) );
            my $oy = int( _align_frac( $self->_align( $child, 'h' ) ) * ( $ih - $ch ) );
            $ox = 0 if $ox < 0;
            $oy = 0 if $oy < 0;
            $self->compute( $child, $ix + $ox, $iy + $oy, $iw, $ih, 'h' );
        }
    }

    method _layout_group_box ( $node, $x, $y, $w, $h ) {
        my $children = $self->_children_of($node);
        return unless @$children;
        my $pad = $node->can('padding') ? $node->padding : 0;
        my $spc = $node->can('spacing') ? $node->spacing : 0;
        my $top = $pad + 12;
        my $ix  = $x + $pad;
        my $iy  = $y + $top;
        my $iw  = $w - ( $pad * 2 );
        my $ih  = $h - $top - $pad;
        $iw = 0 if $iw < 0;
        $ih = 0 if $ih < 0;
        my $main_avail = $ih - ( ( @$children - 1 ) * $spc );
        my $used_fixed = 0;
        my $fill_count = 0;
        my ( %fill, %nat, %explicit, %flex_w, %flex_min, %flex_max );

        for my $child (@$children) {
            my ( $nw, $nh ) = $self->_natural($child);
            $nat{ $child->id } = [ $nw, $nh ];
            my $expl = $child->h;
            $explicit{ $child->id } = $expl;
            my $flex = $child->flex // 0;
            if ( $flex > 0 ) {
                $flex_w{ $child->id }   = $flex;
                $flex_min{ $child->id } = $child->min_h || undef;
                $flex_max{ $child->id } = $child->max_h || undef;
            }
            my $policy = $child->fit_policy('h');
            my $fillc
                = defined $policy &&
                $policy eq 'fill' ? 1 :
                ( ( $child->type eq 'split_view' || $child->type eq 'tab_panel' || $child->type eq 'tree_view' || $child->type eq 'list_view' ) &&
                    !$expl ) ? 1 :
                0;
            $fill{ $child->id } = $fillc;
            if ( $flex > 0 ) {

                # handled by _distribute_flex below
            }
            elsif ($expl)  { $used_fixed += $expl; }
            elsif ($fillc) { $fill_count++; }
            else           { $used_fixed += $nh; }
        }
        my $remain = $main_avail - $used_fixed;
        $remain = 0 if $remain < 0;
        my $flex_alloc = _distribute_flex( \%flex_w, \%flex_min, \%flex_max, $remain );
        my $cy         = $iy;
        for my $child (@$children) {
            my $flex  = $child->flex // 0;
            my $fillc = $fill{ $child->id };
            my $expl  = $explicit{ $child->id };
            my ( $nw, $nh ) = @{ $nat{ $child->id } };
            my $ch
                = $flex > 0 ? ( $flex_alloc->{ $child->id } // 0 ) :
                $expl       ? $expl :
                $fillc      ? int( ( $main_avail - $used_fixed ) / $fill_count ) :
                $nh;
            my $cross = $self->_cross_size( $child, 'w', $iw );
            my $off   = int( _align_frac( $self->_align( $child, 'w' ) ) * ( $iw - $cross ) );
            $off = 0 if $off < 0;
            $self->compute( $child, $ix + $off, $cy, $iw, $ch, 'h' );
            $cy += $child->bh + $spc;
        }
    }

    # Distribute $total across flex children by weight, honoring each child's
    # min/max main-axis constraint. Children that hit a bound are pinned and the
    # remainder is redistributed among the still-flexible ones (water-filling).
    sub _distribute_flex ( $weights, $mins, $maxes, $total ) {
        my ( %alloc, %active );
        $active{$_} = 1 for keys %$weights;
        my $remaining = $total < 0 ? 0 : $total;
        while (%active) {
            my $tw = 0;
            $tw += $weights->{$_} for keys %active;
            last if $tw <= 0;
            my $pinned;
            for my $id ( sort keys %active ) {
                my $want = int( $remaining * $weights->{$id} / $tw );
                my $lo   = $mins->{$id} // 0;
                my $hi   = $maxes->{$id};
                if ( $want < $lo || ( defined $hi && $want > $hi ) ) {
                    my $size = $want < $lo ? $lo : $hi;
                    $alloc{$id} = $size;
                    $remaining -= $size;
                    $remaining = 0 if $remaining < 0;
                    delete $active{$id};
                    $pinned = 1;
                    last;
                }
            }
            last unless $pinned;
        }
        if (%active) {
            my $tw = 0;
            $tw += $weights->{$_} for keys %active;
            if ( $tw > 0 ) {
                for my $id ( keys %active ) {
                    $alloc{$id} = int( $remaining * $weights->{$id} / $tw );
                }
            }
        }
        return \%alloc;
    }

    method _layout_flex ( $container, $dir, $x, $y, $w, $h ) {
        my $children = $self->_children_of($container);
        return unless @$children;
        my $pad     = $container->can('padding') ? $container->padding : 0;
        my $spc     = $container->can('spacing') ? $container->spacing : 0;
        my $inner_x = $x + $pad;
        my $inner_y = $y + $pad;
        my $inner_w = $w - ( $pad * 2 );
        my $inner_h = $h - ( $pad * 2 );
        $inner_w = 0 if $inner_w < 0;
        $inner_h = 0 if $inner_h < 0;
        my $is_col     = ( $dir eq 'vertical' );
        my $main       = $is_col ? 'h' : 'w';
        my $main_avail = ( $is_col ? $inner_h : $inner_w ) - ( ( @$children - 1 ) * $spc );
        $main_avail = 0 if $main_avail < 0;
        my $total_flex = 0;
        my $used_fixed = 0;
        my $fill_count = 0;
        my ( %fill, %nat, %explicit, %flex_w, %flex_min, %flex_max );

        for my $child (@$children) {
            my ( $nw, $nh ) = $self->_natural($child);
            $nat{ $child->id } = [ $nw, $nh ];
            my $expl = $is_col ? $child->h : $child->w;
            $explicit{ $child->id } = $expl;
            my $flex = $child->flex // 0;
            if ( $flex > 0 ) {
                my $lo = $is_col ? $child->min_h : $child->min_w;
                my $hi = $is_col ? $child->max_h : $child->max_w;
                $flex_w{ $child->id }   = $flex;
                $flex_min{ $child->id } = $lo || undef;
                $flex_max{ $child->id } = $hi || undef;    # 0 means unconstrained
            }
            my $policy = $child->fit_policy($main);
            my $fillc  = defined $policy && $policy eq 'fill' ? 1 : (
                (
                    $child->type eq 'scroll_view'    ||
                        $child->type eq 'split_view' ||
                        $child->type eq 'tab_panel'  ||
                        $child->type eq 'tree_view'  ||
                        $child->type eq 'list_view'
                ) &&
                    !$expl
            ) ? 1 : 0;
            $fill{ $child->id } = $fillc;
            if    ( $flex > 0 ) { $total_flex += $flex; }
            elsif ($expl)       { $used_fixed += $expl; }
            elsif ($fillc)      { $fill_count++; }
            else                { $used_fixed += $is_col ? $nh : $nw; }
        }
        my $fill_budget = $main_avail - $used_fixed;
        my $remain      = $main_avail - $used_fixed;
        $remain      = 0 if $remain < 0;
        $fill_budget = 0 if $fill_budget < 0;
        my $flex_alloc = _distribute_flex( \%flex_w, \%flex_min, \%flex_max, $remain );
        my $cx         = $inner_x;
        my $cy         = $inner_y;

        for my $child (@$children) {
            my $flex  = $child->flex // 0;
            my $fillc = $fill{ $child->id };
            my $expl  = $explicit{ $child->id };
            my ( $nw, $nh ) = @{ $nat{ $child->id } };
            my $main_size
                = $flex > 0 ? ( $flex_alloc->{ $child->id } // 0 ) :
                $expl       ? $expl :
                $fillc      ? int( $fill_budget / $fill_count ) :
                ( $is_col ? $nh : $nw );
            if ($is_col) {
                my $cross = $self->_cross_size( $child, 'w', $inner_w );
                my $off   = int( _align_frac( $self->_align( $child, 'w' ) ) * ( $inner_w - $cross ) );
                $off = 0 if $off < 0;
                $self->compute( $child, $cx + $off, $cy, $inner_w, $main_size, 'h' );
                $cy += $child->bh + $spc;
            }
            else {
                my $cell = $child->type eq 'spacer' ?
                    do {
                    my $mx = 0;
                    for my $c (@$children) {
                        next if $c->type eq 'spacer';
                        my $ch = $self->_cross_size( $c, 'h', $inner_h );
                        $mx = $ch if $ch > $mx;
                    }
                    $mx || $inner_h;
                    } :
                    $inner_h;
                my $cross = $self->_cross_size( $child, 'h', $cell );
                my $off   = int( _align_frac( $self->_align( $child, 'h' ) ) * ( $inner_h - $cross ) );
                $off = 0 if $off < 0;
                $self->compute( $child, $cx, $cy + $off, $main_size, $cross, 'w' );
                $cx += $child->bw + $spc;
            }
        }
    }

    method _layout_split ( $node, $x, $y, $w, $h ) {
        my $children = $self->_children_of($node);
        return unless @$children;
        my $vertical = ( $node->can('orientation') ? $node->orientation : 'horizontal' ) ne 'horizontal';
        my $bar      = $node->can('splitter_size') ? ( $node->splitter_size // 6 ) : 6;
        my $first    = $children->[0];
        my $second   = $children->[1];
        if ($vertical) {
            my $total = $h - $bar;
            $total = 0 if $total < 0;
            my $first_h = int( $total * ( $node->can('split') ? ( $node->split // 0.5 ) : 0.5 ) );
            $first_h = $node->min_first           if $node->can('min_first')  && $node->min_first  && $first_h < $node->min_first;
            $first_h = $total - $node->min_second if $node->can('min_second') && $node->min_second && ( $total - $first_h ) < $node->min_second;
            $first_h = 0                          if $first_h < 0;
            $first_h = $total                     if $first_h > $total;
            my $second_h = $total - $first_h;
            $second_h = 0 if $second_h < 0;
            $node->set_bar_bounds( $x, $y + $first_h, $w, $bar ) if $node->can('set_bar_bounds');
            $self->compute( $first,  $x, $y,                   $w, $first_h,  'h' ) if $first;
            $self->compute( $second, $x, $y + $first_h + $bar, $w, $second_h, 'h' ) if $second;
        }
        else {
            my $total = $w - $bar;
            $total = 0 if $total < 0;
            my $first_w = int( $total * ( $node->can('split') ? ( $node->split // 0.5 ) : 0.5 ) );
            $first_w = $node->min_first           if $node->can('min_first')  && $node->min_first  && $first_w < $node->min_first;
            $first_w = $total - $node->min_second if $node->can('min_second') && $node->min_second && ( $total - $first_w ) < $node->min_second;
            $first_w = 0                          if $first_w < 0;
            $first_w = $total                     if $first_w > $total;
            my $second_w = $total - $first_w;
            $second_w = 0 if $second_w < 0;
            $node->set_bar_bounds( $x + $first_w, $y, $bar, $h ) if $node->can('set_bar_bounds');
            $self->compute( $first,  $x,                   $y, $first_w,  $h, 'w' ) if $first;
            $self->compute( $second, $x + $first_w + $bar, $y, $second_w, $h, 'w' ) if $second;
        }
    }

    method _layout_tab ( $node, $x, $y, $w, $h ) {
        my $strip = 32;
        if ( $node->can('active_tab') ) {
            my $at = $node->active_tab;
            return unless $at && $at->child;
            my $pad    = $node->can('padding') ? $node->padding : 10;
            my $body_x = $x + $pad + 2;
            my $body_y = $y + $strip + $pad;
            my $body_w = $w - ( $pad * 2 ) - 4;
            my $body_h = $h - $strip - ( $pad * 2 ) - 4;
            $body_w = 0 if $body_w < 0;
            $body_h = 0 if $body_h < 0;
            $self->compute( $at->child, $body_x, $body_y, $body_w, $body_h, 'h' );
            return;
        }
        my @kids = grep {defined} @{ $node->children };
        return unless @kids;
        my $body_x = $x + 2;
        my $body_y = $y + $strip;
        my $body_w = $w - 4;
        my $body_h = $h - $strip - 2;
        $body_w = 0 if $body_w < 0;
        $body_h = 0 if $body_h < 0;
        $self->compute( $_, $body_x, $body_y, $body_w, $body_h, 'h' ) for @kids;
    }
};
1;
