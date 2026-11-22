use v5.40;
use experimental 'class';
class Uji::Reconciler v0.0.1 {    # VDOM diffing and patching engine

    # Reconcile a list of top-level windows. Windows are matched by id first, then positionally so
    # auto-generated ids (which change every render) do not cause a destroy/recreate storm.
    method patch_windows ( $old_vtrees, $new_vtrees, $driver ) {
        my @old = @$old_vtrees;
        my @paired;
        for my $new_vtree (@$new_vtrees) {
            my $old_idx;
            for my $i ( 0 .. $#old ) {
                next if $paired[$i];
                if ( $old[$i]->id eq $new_vtree->id ) {
                    $old_idx = $i;
                    last;
                }
            }
            unless ( defined $old_idx ) {
                for my $i ( 0 .. $#old ) {
                    next if $paired[$i];
                    $old_idx = $i;
                    last;
                }
            }
            if ( defined $old_idx ) {
                $paired[$old_idx] = 1;
                $self->patch( $old[$old_idx], $new_vtree, $driver, $new_vtree );
            }
            else {
                $driver->mount($new_vtree);
                $driver->mount_children($new_vtree);
            }
        }
        for my $i ( 0 .. $#old ) {
            next                         if $paired[$i];
            $driver->unmount( $old[$i] ) if $driver->can('unmount');
        }
    }

    method _calendar_key ($node) {
        return join "\0", ( $node->month // '' ), ( $node->value // '' ), ( $node->min // '' ), ( $node->max // '' );
    }

    # Options are rebuilt as fresh arrayrefs on every render, so compare their contents rather
    # than their identity. Used for combo/list boxes, whose option lists are native state.
    method _options_changed ( $old, $new ) {
        return 1 unless @$old == @$new;
        for my $i ( 0 .. $#$old ) {
            my $a = $old->[$i];
            my $b = $new->[$i];
            return 1 if ( $a->{value} // '' ) ne ( $b->{value} // '' );
            return 1 if ( $a->{label} // $a->{value} // '' ) ne ( $b->{label} // $b->{value} // '' );
        }
        return 0;
    }

    method _destroy_subtree ( $node, $driver ) {
        return unless $node;
        $self->_destroy_subtree( $_, $driver ) for @{ $node->children };
        $driver->destroy_widget( $node->id );
    }

    method patch ( $old_node, $new_node, $driver, $parent_node_id = undef ) {
        return unless $old_node && $new_node;

        # If types differ or keys differ, replace the subtree
        if ( $old_node->type ne $new_node->type || ( defined $old_node->key && defined $new_node->key && $old_node->key ne $new_node->key ) ) {
            $self->_destroy_subtree( $old_node, $driver );
            $driver->mount_widget( $new_node, $parent_node_id );
            return;
        }
        $new_node->set_id( $old_node->id );
        $driver->update_registry($new_node);

        # Calendar is a composed widget: rebuild its row children when the displayed
        # month, selection or bounds change. Children are synthetic native windows so
        # they cannot be patched in place.
        if ( $old_node->type eq 'calendar' && $new_node->type eq 'calendar' && $self->_calendar_key($old_node) ne $self->_calendar_key($new_node) ) {
            $self->_destroy_subtree( $_, $driver ) for @{ $old_node->children };
            for my $row ( @{ $new_node->children } ) {
                $driver->mount_widget( $row, $new_node->id );
            }
            return;
        }

        # Mount-only props require native control recreation (e.g. styles baked in at CreateWindowEx)
        if ( $old_node->can('_mount_only_props') ) {
            for my $prop ( @{ $old_node->_mount_only_props } ) {
                if ( ( $old_node->$prop // '' ) ne ( $new_node->$prop // '' ) ) {
                    $driver->recreate_node( $old_node->id, $new_node ) if $driver->can('recreate_node');
                    last;
                }
            }
        }

        # Check options before value/selection: repopulating a combo/list resets the native
        # selection, so the value diff that follows re-applies the model's choice.
        if ( $new_node->type eq 'combo_box' || $new_node->type eq 'list_box' ) {
            if ( $self->_options_changed( $old_node->options, $new_node->options ) ) {
                $driver->set_prop( $new_node->id, 'options', $new_node->options );
            }
        }

        # Check scroll_y / scroll_x (ScrollView)
        if ( $old_node->can('scroll_y') && $new_node->can('scroll_y') ) {
            if ( ( $old_node->scroll_y // 0 ) != ( $new_node->scroll_y // 0 ) ) {
                $driver->set_prop( $new_node->id, 'scroll_y', $new_node->scroll_y );
            }
        }
        if ( $old_node->can('scroll_x') && $new_node->can('scroll_x') ) {
            if ( ( $old_node->scroll_x // 0 ) != ( $new_node->scroll_x // 0 ) ) {
                $driver->set_prop( $new_node->id, 'scroll_x', $new_node->scroll_x );
            }
        }

        # Check scroll_to_row (ListView)
        if ( $old_node->can('scroll_to_row') && $new_node->can('scroll_to_row') ) {
            if ( ( $old_node->scroll_to_row // -1 ) != ( $new_node->scroll_to_row // -1 ) ) {
                $driver->set_prop( $new_node->id, 'scroll_to_row', $new_node->scroll_to_row );
            }
        }

        # Check title (Window)
        if ( $old_node->can('title') && $new_node->can('title') ) {
            if ( ( $old_node->title // '' ) ne ( $new_node->title // '' ) ) {
                $driver->set_prop( $new_node->id, 'title', $new_node->title );
            }
        }

        # Check label (Text/Buttons/Checkbox/Radio/ToggleSwitch)
        if ( $old_node->can('label') && $new_node->can('label') ) {
            if ( ( $old_node->label // '' ) ne ( $new_node->label // '' ) ) {
                $driver->set_prop( $new_node->id, 'label', $new_node->label );
            }
        }

        # Check value (TextInput, Password, MultilineText, Slider, DatePicker, SpinBox, ProgressBar)
        if ( $old_node->can('value') && $new_node->can('value') && $new_node->type ne 'radio_group' ) {
            if ( ( $old_node->value // '' ) ne ( $new_node->value // '' ) ) {
                $driver->set_prop( $new_node->id, 'value', $new_node->value );
            }
        }

        # Check indeterminate (ProgressBar)
        if ( $old_node->can('indeterminate') && $new_node->can('indeterminate') ) {
            if ( ( $old_node->indeterminate // 0 ) != ( $new_node->indeterminate // 0 ) ) {
                $driver->set_prop( $new_node->id, 'indeterminate', $new_node->indeterminate );
            }
        }

        # Check selection (ListBox)
        if ( $old_node->can('selection') && $new_node->can('selection') ) {
            if ( ( $old_node->selection // '' ) ne ( $new_node->selection // '' ) ) {
                $driver->set_prop( $new_node->id, 'selection', $new_node->selection );
            }
        }

        # Check range (Slider, SpinBox)
        if ( $old_node->can('min') && $new_node->can('min') ) {
            if ( ( $old_node->min // '' ) ne ( $new_node->min // '' ) ) {
                $driver->set_prop( $new_node->id, 'min', $new_node->min );
            }
        }
        if ( $old_node->can('max') && $new_node->can('max') ) {
            if ( ( $old_node->max // '' ) ne ( $new_node->max // '' ) ) {
                $driver->set_prop( $new_node->id, 'max', $new_node->max );
            }
        }

        # Check step (Slider, SpinBox)
        if ( $old_node->can('step') && $new_node->can('step') ) {
            if ( ( $old_node->step // '' ) ne ( $new_node->step // '' ) ) {
                $driver->set_prop( $new_node->id, 'step', $new_node->step );
            }
        }

        # Check enabled (all widgets)
        if ( $old_node->can('enabled') && $new_node->can('enabled') ) {
            if ( ( $old_node->enabled // 1 ) != ( $new_node->enabled // 1 ) ) {
                $driver->set_prop( $new_node->id, 'enabled', $new_node->enabled );
            }
        }

        # Check visible (all widgets)
        if ( $old_node->can('visible') && $new_node->can('visible') ) {
            if ( ( $old_node->visible // 1 ) != ( $new_node->visible // 1 ) ) {
                $driver->set_prop( $new_node->id, 'visible', $new_node->visible );
            }
        }

        # Check focused
        if ( $old_node->can('focused') && $new_node->can('focused') ) {
            if ( ( $old_node->focused // 0 ) != ( $new_node->focused // 0 ) ) {
                $driver->set_prop( $new_node->id, 'focused', $new_node->focused );
            }
        }

        # Check tooltip
        if ( $old_node->can('tooltip') && $new_node->can('tooltip') ) {
            if ( ( $old_node->tooltip // '' ) ne ( $new_node->tooltip // '' ) ) {
                $driver->set_prop( $new_node->id, 'tooltip', $new_node->tooltip );
            }
        }

        # Check checked (Checkbox, ToggleSwitch)
        if ( $old_node->can('checked') && $new_node->can('checked') ) {
            if ( ( $old_node->checked // 0 ) != ( $new_node->checked // 0 ) ) {
                $driver->set_prop( $new_node->id, 'checked', $new_node->checked );
            }
        }

        # Check readonly / maxlength (TextInput, Password, MultilineText)
        if ( $old_node->can('readonly') && $new_node->can('readonly') ) {
            if ( ( $old_node->readonly // 0 ) != ( $new_node->readonly // 0 ) ) {
                $driver->set_prop( $new_node->id, 'readonly', $new_node->readonly );
            }
        }
        if ( $old_node->can('maxlength') && $new_node->can('maxlength') ) {
            if ( ( $old_node->maxlength // 0 ) != ( $new_node->maxlength // 0 ) ) {
                $driver->set_prop( $new_node->id, 'maxlength', $new_node->maxlength );
            }
        }

        # Check split (SplitView)
        if ( $old_node->can('split') && $new_node->can('split') ) {
            if ( ( $old_node->split // 0 ) != ( $new_node->split // 0 ) ) {
                $driver->set_prop( $new_node->id, 'split', $new_node->split );
            }
        }

        # Check selected (TabPanel / ListView)
        if ( $old_node->can('selected') && $new_node->can('selected') ) {
            my $changed = 0;
            my $os      = $old_node->selected;
            my $ns      = $new_node->selected;
            if ( ref $os eq 'ARRAY' && ref $ns eq 'ARRAY' ) {
                $changed = 1 unless @$os == @$ns;
                unless ($changed) {
                    for my $i ( 0 .. $#$os ) {
                        if ( $os->[$i] != $ns->[$i] ) { $changed = 1; last; }
                    }
                }
            }
            elsif ( ref $os eq 'ARRAY' || ref $ns eq 'ARRAY' ) {
                $changed = 1;
            }
            else {
                $changed = 1 if ( $os // -1 ) != ( $ns // -1 );
            }
            if ($changed) {
                $driver->set_prop( $new_node->id, 'selected', $new_node->selected );
            }
        }

        # Canvas: repaint when the callback or the redraw counter changes
        if ( $new_node->type eq 'canvas' ) {
            if ( ( $old_node->on_draw // '' ) ne ( $new_node->on_draw // '' ) ) {
                $driver->set_prop( $new_node->id, 'on_draw', $new_node->on_draw ) if $driver->can('set_prop');
            }
            if ( ( $old_node->redraw // 0 ) != ( $new_node->redraw // 0 ) ) {
                $driver->set_prop( $new_node->id, 'redraw', $new_node->redraw );
            }
        }

        # Menu bar descriptor tree (Window)
        if ( $old_node->can('menu_bar') && $new_node->can('menu_bar') ) {
            if ( $self->_menu_key( $old_node->menu_bar ) ne $self->_menu_key( $new_node->menu_bar ) ) {
                $driver->set_prop( $new_node->id, 'menu_bar', $new_node->menu_bar );
            }
        }

        # Check ListView columns vs rows
        if ( $new_node->type eq 'list_view' ) {
            if ( $self->_list_view_columns_changed( $old_node, $new_node ) ) {
                $driver->set_prop( $new_node->id, 'columns', $new_node );
            }
            elsif ( $self->_list_view_data_changed( $old_node, $new_node ) ) {
                $driver->set_prop( $new_node->id, 'rows', $new_node );
            }
        }

        # TreeView snapshots its hierarchy and expansion list; selection is handled
        # by the generic value diff above so a selection-only change stays cheap.
        if ( $new_node->type eq 'tree_view' ) {
            if ( $self->_tree_nodes_key( $old_node->nodes ) ne $self->_tree_nodes_key( $new_node->nodes ) ) {
                $driver->set_prop( $new_node->id, 'nodes', $new_node );
            }
            if ( $self->_tree_expanded_key( $old_node->expanded ) ne $self->_tree_expanded_key( $new_node->expanded ) ) {
                $driver->set_prop( $new_node->id, 'expanded', $new_node->expanded );
            }
        }

        # Window geometry / state (topmost, min/max, minimized, maximized)
        if ( $old_node->can('topmost') && $new_node->can('topmost') ) {
            if ( ( $old_node->topmost // 0 ) != ( $new_node->topmost // 0 ) ) {
                $driver->set_prop( $new_node->id, 'topmost', $new_node->topmost );
            }
        }
        for my $p (qw[minimized maximized]) {
            if ( $old_node->can($p) && $new_node->can($p) ) {
                if ( ( $old_node->$p // 0 ) != ( $new_node->$p // 0 ) ) {
                    $driver->set_prop( $new_node->id, $p, $new_node->$p );
                }
            }
        }
        for my $p (qw[ min_w min_h max_w max_h ]) {
            if ( $old_node->can($p) && $new_node->can($p) ) {
                if ( ( $old_node->$p // 0 ) != ( $new_node->$p // 0 ) ) {
                    $driver->set_prop( $new_node->id, $p, $new_node->$p );
                }
            }
        }

        # Appearance props shared by every control
        for my $p (qw[ color background ]) {
            if ( $old_node->can($p) && ( $old_node->$p // '' ) ne ( $new_node->$p // '' ) ) {
                $driver->set_prop( $new_node->id, $p, $new_node->$p );
            }
        }
        for my $p (qw[ font font_size ]) {
            if ( $old_node->can($p) && ( $old_node->$p // '' ) ne ( $new_node->$p // '' ) ) {
                $driver->set_prop( $new_node->id, $p, $new_node->$p );
            }
        }

        # Check Bounds (skip window its size is managed by the OS)
        if ( $old_node->type ne 'window' ) {
            if ( $old_node->bx != $new_node->bx ||
                $old_node->by != $new_node->by ||
                $old_node->bw != $new_node->bw ||
                $old_node->bh != $new_node->bh ) {
                $driver->move_widget( $new_node->id, $new_node->bx, $new_node->by, $new_node->bw, $new_node->bh );
            }
        }

        # Reconcile child collection passing the current container id
        $self->_patch_children( $old_node, $new_node, $driver );

        # Overlay layers are native sibling windows; raise the full stack after patching
        if ( $new_node->type eq 'overlay' && $driver->can('_apply_overlay') ) {
            $driver->_apply_overlay($new_node);
        }
        if ( $new_node->type eq 'scroll_view' && $driver->can('_place_scrollbars') ) {
            $driver->_place_scrollbars( $new_node->id );
            $driver->_apply_scroll( $new_node->id ) if $driver->can('_apply_scroll');
        }

        # RadioGroup selection: diff AFTER the child loop so the radio children carry their
        # transferred IDs and set_prop can route BM_SETCHECK updates to them.
        if ( $old_node->can('value') && $new_node->can('value') && $new_node->type eq 'radio_group' ) {
            if ( ( $old_node->value // '' ) ne ( $new_node->value // '' ) ) {
                $driver->set_prop( $new_node->id, 'value', $new_node->value );
            }
        }
    }

    method _patch_children ( $old_node, $new_node, $driver ) {
        my $old_children = $old_node->children // [];
        my $new_children = $new_node->children // [];
        return unless @$old_children || @$new_children;
        my %old_by_key;
        my @old_unkeyed;
        for my $child (@$old_children) {
            if ( defined $child->key && $child->key ne '' ) {
                $old_by_key{ $child->key } = $child;
            }
            else {
                push @old_unkeyed, $child;
            }
        }
        my @matched_pairs;
        my @to_mount;
        for my $new_child (@$new_children) {
            my $matched_old = undef;
            if ( defined $new_child->key && $new_child->key ne '' ) {
                if ( exists $old_by_key{ $new_child->key } ) {
                    $matched_old = delete $old_by_key{ $new_child->key };
                }
            }
            else {
                if (@old_unkeyed) {
                    $matched_old = shift @old_unkeyed;
                }
            }
            if ($matched_old) {
                push @matched_pairs, [ $matched_old, $new_child ];
            }
            else {
                push @to_mount, $new_child;
            }
        }

        # Destroy old unreferenced children
        $self->_destroy_subtree( $_, $driver ) for values %old_by_key, @old_unkeyed;

        # Patch matched existing children passing current container node ID
        $self->patch( $_->[0], $_->[1], $driver, $new_node->id ) for @matched_pairs;

        # Mount brand-new children passing current container node ID
        $driver->mount_widget( $_, $new_node->id ) for @to_mount;
    }

    method _list_view_columns_changed ( $old_node, $new_node ) {
        my $old_cols = $old_node->columns // [];
        my $new_cols = $new_node->columns // [];
        return 1 unless @$old_cols == @$new_cols;
        for my $i ( 0 .. $#$old_cols ) {
            return 1 if ( $old_cols->[$i]{id}    // '' ) ne ( $new_cols->[$i]{id}    // '' );
            return 1 if ( $old_cols->[$i]{text}  // '' ) ne ( $new_cols->[$i]{text}  // '' );
            return 1 if ( $old_cols->[$i]{type}  // '' ) ne ( $new_cols->[$i]{type}  // '' );
            return 1 if ( $old_cols->[$i]{align} // '' ) ne ( $new_cols->[$i]{align} // '' );
            return 1 if ( $old_cols->[$i]{width} // '' ) ne ( $new_cols->[$i]{width} // '' );
        }
        return 0;
    }

    method _list_view_data_changed ( $old_node, $new_node ) {
        return 1 if ( $old_node->sort_column    // '' ) ne ( $new_node->sort_column       // '' );
        return 1 if ( $old_node->sort_direction // 'asc' ) ne ( $new_node->sort_direction // 'asc' );
        return 1 if ( $old_node->multiselect    // 0 ) != ( $new_node->multiselect // 0 );
        return 1 if ( $old_node->checkboxes     // 0 ) != ( $new_node->checkboxes  // 0 );
        return 1 if ( $old_node->virtual        // 0 ) != ( $new_node->virtual     // 0 );

        # In virtual mode, always refresh when the view re-renders so on_row reflects the latest model data
        if ( $new_node->virtual ) {    # XXX - This could waste a lot of cycles; we need to diff old vs. new virtual data somehow
            return 1;
        }
        my $old_cols = $old_node->columns // [];
        my $new_cols = $new_node->columns // [];
        return 1 unless @$old_cols == @$new_cols;
        for my $i ( 0 .. $#$old_cols ) {
            return 1 if ( $old_cols->[$i]{text}     // '' ) ne ( $new_cols->[$i]{text}  // '' );
            return 1 if ( $old_cols->[$i]{width}    // '' ) ne ( $new_cols->[$i]{width} // '' );
            return 1 if ( $old_cols->[$i]{type}     // '' ) ne ( $new_cols->[$i]{type}  // '' );
            return 1 if ( $old_cols->[$i]{editable} // 0 ) != ( $new_cols->[$i]{editable} // 0 );
        }
        my $old_rows = $old_node->rows // [];
        my $new_rows = $new_node->rows // [];
        return 1 unless @$old_rows == @$new_rows;
        for my $r ( 0 .. $#$old_rows ) {
            my $or = $old_rows->[$r];
            my $nr = $new_rows->[$r];
            if ( ref $or eq 'HASH' && ref $nr eq 'HASH' ) {
                return 1 if ( $or->{checked} // 0 ) != ( $nr->{checked} // 0 );
                for my $col (@$new_cols) {
                    my $cid = $col->{id} // $col->{text} // '';
                    return 1 if ( $or->{$cid} // '' ) ne ( $nr->{$cid} // '' );
                }
            }
            elsif ( ref $or eq 'ARRAY' && ref $nr eq 'ARRAY' ) {
                return 1 unless @$or == @$nr;
                for my $c ( 0 .. $#$or ) {
                    return 1 if ( $or->[$c] // '' ) ne ( $nr->[$c] // '' );
                }
            }
            else {
                return 1 if ( $or // '' ) ne ( $nr // '' );
            }
        }
        return 0;
    }

    method _tree_nodes_key ($items) {
        my $encode = sub ($v) { defined $v ? length($v) . ':' . $v : 'U' };
        my $walk;
        $walk = sub ($list) {
            my @parts;
            for my $item ( @{ $list // [] } ) {
                if ( ref $item eq 'HASH' ) {
                    my $kids = $item->{children} // $item->{nodes} // [];
                    push @parts, 'N' . $encode->( $item->{value} ) . $encode->( $item->{label} ) . $walk->($kids);
                }
                else {
                    push @parts, 'S' . $encode->($item);
                }
            }
            return '[' . join( ',', @parts ) . ']';
        };
        return $walk->($items);
    }

    method _tree_expanded_key ($expanded) {
        return join ',', map { defined $_ ? length($_) . ':' . $_ : 'U' } @{ $expanded // [] };
    }

    method _menu_key ($mb) {
        my $s = '';
        my $walk;
        $walk = sub {
            for my $it ( @{ $_[0] // [] } ) {
                $s
                    .= '(' .
                    ( $it->{label} // '' ) . '|' .
                    ( $it->{id}    // '' ) .
                    ( $it->{separator}       ? '|s'                             : '' ) .
                    ( $it->{checked}         ? '|c'                             : '' ) .
                    ( defined $it->{enabled} ? ( $it->{enabled} ? '|e' : '|d' ) : '' ) .
                    ( $it->{shortcut} // '' );
                $walk->( $it->{children} ) if $it->{children};
                $s .= ')';
            }
        };
        $walk->( $mb && $mb->can('items') ? $mb->items : [] );
        return $s;
    }
};
1;
